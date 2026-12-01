function [bestCoordinates, bestObjective, output] = optimizeContinuousLayout( ...
    initialCoordinates, wd, ws, terrain, params)
% optimizeContinuousLayout 使用 patternsearch 進行連續座標最佳化
%
% 1.3 Additional stopping rule:
%   如果 params.useStage2EtaStop = true，則使用 OutputFcns 檢查
%   Stage 2 目標函數的相對改善幅度：
%
%       relImprove = (previousBest - currentBest) / max(abs(previousBest), eps)
%
%   若 relImprove < params.stage2EtaTol，則提前停止 patternsearch。
%
% 注意：
%   這裡不另外新增 k_max 參數，MaxIter 仍保留在 patternsearch options 中。

    %% 1. 取得風機數量

    nTurbine = size(initialCoordinates, 1);

    %% 2. 設定上下界
    %
    % 原本 code：
    %   LB = zeros(nTs,2);
    %   UB = repmat([4320,6640],nTs,1);
    %
    % 這裡 4320 和 6640 其實是圖片尺寸乘上 scale：
    %   row 最大約 432 * 10 = 4320
    %   column 最大約 664 * 10 = 6640

    lowerBound = zeros(nTurbine, 2);

    upperBound = repmat( ...
        [terrain.imageSize(1), terrain.imageSize(2)] .* terrain.scale, ...
        nTurbine, 1);

    %% 3. 讀取 1.3 eta stopping 參數

    useStage2EtaStop = isfield(params, 'useStage2EtaStop') && params.useStage2EtaStop;

    if isfield(params, 'stage2EtaTol')
        stage2EtaTol = params.stage2EtaTol;
    else
        stage2EtaTol = 1e-5;
    end

    % 清掉前一次 patternsearch 可能留下的診斷資訊
    if isappdata(0, 'stage2EtaStopInfo')
        rmappdata(0, 'stage2EtaStopInfo');
    end

    %% 4. 設定 patternsearch 選項
    %
    % MaxIter 保留你目前原本設定的 100。
    % eta_tol 不是 TolMesh；eta_tol 會透過 OutputFcns 另外檢查 objective 改善比例。

    options = psoptimset( ...
        'Display', 'iter', ...
        'PollMethod', 'GPSPositiveBasis2N', ...
        'PollingOrder', 'Success', ...
        'MaxIter', 100, ...
        'TolMesh', 1e-3, ...
        'ScaleMesh', 'On', ...
        'Cache', 'off', ...
        'TolX', 1e-100, ...
        'MeshRotate', 'on', ...
        'PlotFcns', @psplotbestf, ...
        'SearchMethod', @GPSPositiveBasis2N);

    if useStage2EtaStop
        options = psoptimset(options, ...
            'OutputFcns', @(optimvalues, options, flag) ...
                stage2RelativeImprovementStop(optimvalues, options, flag, stage2EtaTol));
    end

    %% 5. 建立 objective function
    %
    % evaluateWindFarmContinuous 這個函數有兩個輸出值，若只有輸出一個則輸出第一個輸出值。

    objectiveFunction = @(coordinates)evaluateWindFarmContinuous(coordinates, wd, ws, terrain, params);

    %% 6. 執行 patternsearch

    [bestCoordinates, bestObjective, exitFlag, output] = patternsearch( ...
        objectiveFunction, ...
        initialCoordinates, ...
        [], [], [], [], ...
        lowerBound, upperBound, ...
        [], ...
        options);

    %% 7. 將 patternsearch 的 exitFlag 與 1.3 診斷資訊一起放進 output

    output.exitFlag = exitFlag;

    output.stage2EtaStop.useStage2EtaStop = useStage2EtaStop;
    output.stage2EtaStop.stage2EtaTol = stage2EtaTol;

    if isappdata(0, 'stage2EtaStopInfo')
        output.stage2EtaStop.info = getappdata(0, 'stage2EtaStopInfo');
        rmappdata(0, 'stage2EtaStopInfo');
    else
        output.stage2EtaStop.info = struct( ...
            'triggered', false, ...
            'triggerIteration', NaN, ...
            'lastRelativeImprovement', NaN, ...
            'numberOfAcceptedImprovements', 0);
    end

end
