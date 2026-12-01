function results = runOneWindSample(nWindSample, seedIndex)
% runOneWindSample
% 對單一風況樣本數 nWindSample 執行完整風場最佳化
%
% 目的：
%   1. 讀取指定樣本數的風況資料
%   2. 讀取地形與候選風機位置
%   3. 使用離散 heuristic 篩選風機位置
%   4. 使用 patternsearch 進行連續座標最佳化
%   5. 回傳 results，由 cycle_run.m 統一儲存與整理
    totalTimer = tic;
    %% 1. 基本參數設定

    % 候選風機位置數量
    params.nCandidate = 123;

    % 記錄目前使用的風況樣本數
    params.nWindSample = nWindSample;
    params.seedIndex = seedIndex;
    % 地形圖片設定
    params.imageFile = 'try.jpg';
    params.imageThreshold = 0.2;
    params.candidateSpacingPixel = 15;
    params.coordinateScale = 10;

    % 排序方法
    params.sortingMethod = 'projection';

    % Wake model 方法
    params.wakeModelMethod = 'partialOverlap';

    % 1.1 Precomputation：binary 離散階段使用預先計算的 pairwise wake table
    params.useWakePrecompute = true;

    % 1.2 Layout cache：儲存已評估過的 binary layout objective values
    % cacheID 必須對應目前 training scenario set，避免不同 seed/樣本數共用 cache。
    % params.useLayoutCache = true;
    params.useLayoutCache = false;
    params.layoutCacheID = sprintf('nWindSample_%d_seed_%d', nWindSample, seedIndex);

    % 1.3 Stage 2 relative-improvement stopping rule
    % k_max 不另外新增，仍使用 optimizeContinuousLayout.m 裡 patternsearch 的 MaxIter = 100。
    % eta_tol 不是 TolMesh，而是目標函數相對改善門檻。
    
    % params.useStage2EtaStop = true;
    params.useStage2EtaStop = false;
    params.stage2EtaTol = 1e-5;

    % 2. Screened-neighborhood RAD for Phase II
    % This is a heuristic acceleration for Phase II.
    % It restricts the swap neighborhood by first selecting the top K most
    % promising inactive candidate points according to one-point addition scores.
    
    % params.useScreenedNeighborhood = true;
    params.useScreenedNeighborhood = false;
    params.screenedNeighborhoodK = 5;

    % 3. Two-sample or adaptive sample-size move evaluation for Phase II
    % This is a heuristic acceleration for Phase II.
    % Candidate moves are first evaluated on a smaller scenario subset Xi_m0.
    % Only the top L moves are then reevaluated using the full training scenario set Xi_m.
    % The final acceptance decision is still based on the full-sample objective.
    
    % params.useTwoSampleMoveEvaluation = true;
    params.useTwoSampleMoveEvaluation = false;
    params.twoSampleScenarioCount = 40;   % m0. For nWindSample = 50, m = 200, so m0 = 40 means 10 samples per regime.
    params.twoSampleTopL = 10;             % L. Number of preliminary-best moves confirmed using full Xi_m.

    %% Algorithm 1 Phase I 方法

    params.phaseIMethod = 'delta';
    params.phaseITolerance = 0;

    %% Algorithm 1 Phase II 參數

    params.usePhaseIINeighborhood = true;
    params.phaseIITolerance = 1e-14;
    params.phaseIIMaxIterations = 100;

    %% 風機與 wake model 參數

    params.CT = 0.88;
    params.hubHeight = 60;
    params.roughness = 0.3;
    params.rotorRadius = 20;
    params.wakeDecay = 0.5 / log(params.hubHeight / params.roughness);
    
    % Wake strength scaling factor  
    params.wakeStrengthFactor = 1;
    
    % 最佳化限制與懲罰設定
    params.minTurbineDistance = 150;
    params.infeasiblePenalty = 1e6;

    %% Power curve 參數，對應 3.4 節

    params.cutInSpeed = 6;
    params.ratedSpeed = 12;
    params.cutOutSpeed = 25;
    params.ratedPower = 0.3 * params.ratedSpeed^3;

    % 單一 operating period 的時間長度
    params.operatingPeriodDuration = 1;

    %% 3.5 Annual energy / CEEP 參數

    params.operatingPeriodsPerYear = 8760;

    %% 2. 讀取風況資料

    fprintf('\n讀取 nWindSample = %d, seed = %d 的風況資料\n', nWindSample, seedIndex);
    dataFolder = 'wind_data';
    
    windDirectionFile = fullfile(dataFolder, ...
        sprintf('wind_direction_%d_seed%d.xlsx', nWindSample, seedIndex));
    
    windSpeedFile = fullfile(dataFolder, ...
        sprintf('wind_speed_%d_seed%d.xlsx', nWindSample, seedIndex));

    if ~isfile(windDirectionFile)
        error('找不到風向檔案：%s', windDirectionFile);
    end

    if ~isfile(windSpeedFile)
        error('找不到風速檔案：%s', windSpeedFile);
    end

    wdRaw = readcell(windDirectionFile);
    wsRaw = readcell(windSpeedFile);

    % Excel 格式：
    % row 1       ：樣本編號
    % row 2       ：summer_day
    % row 3       ：summer_night
    % row 4       ：winter_day
    % row 5       ：winter_night
    % column 1    ：分類名稱
    % column 2:end：風向/風速數值
    wd = cell2mat(wdRaw(2:5, 2:end));
    ws = cell2mat(wsRaw(2:5, 2:end));

    if ~isequal(size(wd), size(ws))
        error('wd 和 ws 尺寸不一致：wd = %s, ws = %s', ...
            mat2str(size(wd)), mat2str(size(ws)));
    end

    if size(wd, 1) ~= 4
        error('wd 應該是 4 x nWindSample，但目前是 %s', ...
            mat2str(size(wd)));
    end

    if size(wd, 2) ~= nWindSample
        warning('讀到的樣本數和 nWindSample 不一致：讀到 %d，設定 %d', ...
            size(wd, 2), nWindSample);
    end

    fprintf('wd size = %d x %d\n', size(wd, 1), size(wd, 2));
    fprintf('ws size = %d x %d\n', size(ws, 1), size(ws, 2));
    %% 3. 讀取地形與候選風機位置

    terrain = loadTerrain(params);

    fprintf('候選風機位置數量：%d\n', size(terrain.candidateLocations, 1));

    if size(terrain.candidateLocations, 1) ~= params.nCandidate
        warning('terrain.candidateLocations 數量 = %d，但 params.nCandidate = %d', ...
            size(terrain.candidateLocations, 1), params.nCandidate);
    end

    %% 3.1 預先計算離散階段 pairwise wake quantities
    % 這是 1.1 Precomputation of Discrete-Stage Pairwise Wake Quantities。
    % terrain.wakeTable 會被 evaluateWindFarmBinary.m 直接使用。

    wakePrecomputeTime = 0;

    if isfield(params, 'useWakePrecompute') && params.useWakePrecompute

        wakePrecomputeTimer = tic;

        terrain.wakeTable = precomputeDiscreteWakeQuantities(wd, terrain, params);

        wakePrecomputeTime = toc(wakePrecomputeTimer);

        fprintf('wake precomputation 總時間：%.2f 秒 = %.2f 分鐘\n', ...
            wakePrecomputeTime, wakePrecomputeTime / 60);

    end

    %% 3.2 初始化 layout cache
    % 這是 1.2 Caching Evaluated Layouts。
    % 每一個 nWindSample/seed 對應一組 training scenario set，因此每次 trial
    % 開始前都要重設 cache，避免沿用前一個 trial 的 objective values。

    if isfield(params, 'useLayoutCache') && params.useLayoutCache
        windFarmBinaryLayoutCache('reset', params.layoutCacheID);
        fprintf('layout cache 已初始化：%s\n', params.layoutCacheID);
    end

    %% 4. 建立初始 binary layout

    x0 = ones(1, params.nCandidate);

    %% 5. 執行離散 pruning heuristic

    [xBestBinary, history] = runPruningHeuristic( ...
        x0, wd, ws, terrain, params);

    fprintf('離散階段最佳目標函式值：%.12e\n', history.bestObjective);
    fprintf('離散階段選到的風機數量：%d\n', sum(xBestBinary));

    %% 6. 將 binary layout 轉成座標

    xBestCoordinates = binaryToCoordinates(xBestBinary, terrain);

    %% 7. 執行連續座標最佳化
    stage2Timer = tic;

    [xBestContinuous, fBestContinuous, output] = optimizeContinuousLayout( ...
        xBestCoordinates, wd, ws, terrain, params);

    stage2Time = toc(stage2Timer);
    
    fprintf('第二階段 patternsearch 時間：%.2f 秒 = %.2f 分鐘\n', ...
    stage2Time, stage2Time / 60);

    fprintf('連續最佳化後目標函式值：%.12e\n', fBestContinuous);

    %% 8. 重新計算 Level 1 / Level 2 details

    [OF_level1, ~, detailsLevel1] = evaluateWindFarmBinary( ...
        xBestBinary, wd, ws, terrain, params);

    [OF_level2, detailsLevel2] = evaluateWindFarmContinuous( ...
        xBestContinuous, wd, ws, terrain, params);

    %% 8.1 讀取 layout cache 診斷資訊

    if isfield(params, 'useLayoutCache') && params.useLayoutCache
        layoutCacheStats = windFarmBinaryLayoutCache('stats', params.layoutCacheID);
    else
        layoutCacheStats = struct();
        layoutCacheStats.cacheID = "disabled";
        layoutCacheStats.nRequests = 0;
        layoutCacheStats.nHits = 0;
        layoutCacheStats.nMisses = 0;
        layoutCacheStats.nStoredLayouts = 0;
        layoutCacheStats.nComputedEvaluations = 0;
        layoutCacheStats.hitRate = 0;
        layoutCacheStats.missRate = 0;
    end

    %% 9. 整理回傳結果
    totalTime = toc(totalTimer);
    results = struct();
    results.timing.totalTimeSeconds = totalTime;
    results.timing.totalTimeMinutes = totalTime / 60;
    results.timing.wakePrecomputeTimeSeconds = wakePrecomputeTime;
    results.timing.wakePrecomputeTimeMinutes = wakePrecomputeTime / 60;
    
    results.timing.phaseITimeSeconds = history.timing.phaseITimeSeconds;
    results.timing.phaseIITimeSeconds = history.timing.phaseIITimeSeconds;
    results.timing.stage1TotalTimeSeconds = history.timing.stage1TotalTimeSeconds;
    
    results.timing.stage2TimeSeconds = stage2Time;
    results.timing.stage2TimeMinutes = stage2Time / 60;

    results.layoutCacheStats = layoutCacheStats;

    
    results.nWindSample = nWindSample;
    results.seedIndex = seedIndex;
    results.windDirectionFile = windDirectionFile;
    results.windSpeedFile = windSpeedFile;  
    results.params = params;
    results.wd = wd;
    results.ws = ws;

    % 儲存結果時不把大型 wakeTable 存進 results.terrain，避免每個 .mat 檔過大。
    terrainForResults = terrain;
    if isfield(terrainForResults, 'wakeTable')
        terrainForResults = rmfield(terrainForResults, 'wakeTable');
    end

    results.terrain = terrainForResults;

    results.xBestBinary = xBestBinary;
    results.xBestCoordinates = xBestCoordinates;
    results.xBestContinuous = xBestContinuous;

    results.history = history;
    results.fBestContinuous = fBestContinuous;
    results.output = output;

    results.OF_level1 = OF_level1;
    results.OF_level2 = OF_level2;

    results.detailsLevel1 = detailsLevel1;
    results.detailsLevel2 = detailsLevel2;

    %% 10. 印出 summary

    fprintf('\n========== Optimization Summary ==========\n');

    fprintf('%-30s %15s %15s\n', ...
        'Metric', 'Level 1', 'Level 2');

    fprintf('%-30s %15d %15d\n', ...
        'Number of turbines', ...
        detailsLevel1.nTurbine, ...
        detailsLevel2.nTurbine);

    fprintf('%-30s %15.6f %15.6f\n', ...
        'Expected annual energy', ...
        detailsLevel1.annualEnergy, ...
        detailsLevel2.annualEnergy);

    fprintf('%-30s %15.12e %15.12e\n', ...
        'CEEP', ...
        detailsLevel1.CEEP, ...
        detailsLevel2.CEEP);

    fprintf('%-30s %15.6f %15.6f\n', ...
        'Annual total cost', ...
        detailsLevel1.cost, ...
        detailsLevel2.cost);

    fprintf('==========================================\n');

    fprintf('nWindSample = %d 最佳化完成\n', nWindSample);

    fprintf('\n========== Timing Summary ==========\n');
    fprintf('Total time          : %.2f 秒 = %.2f 分鐘\n', ...
        totalTime, totalTime / 60);
    fprintf('Stage 1 Phase I     : %.2f 秒 = %.2f 分鐘\n', ...
        history.timing.phaseITimeSeconds, history.timing.phaseITimeSeconds / 60);
    fprintf('Stage 1 Phase II    : %.2f 秒 = %.2f 分鐘\n', ...
        history.timing.phaseIITimeSeconds, history.timing.phaseIITimeSeconds / 60);
    fprintf('Stage 2 patternsearch: %.2f 秒 = %.2f 分鐘\n', ...
        stage2Time, stage2Time / 60);
    fprintf('\n========== Layout Cache Summary ==========\n');
    fprintf('Objective requests : %d\n', layoutCacheStats.nRequests);
    fprintf('Cache hits         : %d\n', layoutCacheStats.nHits);
    fprintf('Cache misses       : %d\n', layoutCacheStats.nMisses);
    fprintf('Stored layouts     : %d\n', layoutCacheStats.nStoredLayouts);
    fprintf('Cache hit rate     : %.2f%%\n', 100 * layoutCacheStats.hitRate);

    fprintf('====================================\n');

end