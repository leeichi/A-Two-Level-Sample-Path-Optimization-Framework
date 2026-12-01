%% validateSixStagePeriodCEEP.m
% 驗證 Stage 1 / Stage 2 layout 在三種歷史風資料期間下的 CEEP。
%
% 六種情境：
%   1. Stage 2，2023.04-2026.03
%   2. Stage 2，2024.04-2026.03
%   3. Stage 2，2025.04-2026.03
%   4. Stage 1，2023.04-2026.03
%   5. Stage 1，2024.04-2026.03
%   6. Stage 1，2025.04-2026.03
%
% 每一個 Training sample size 對 seed 1:70 取平均，並輸出：
%   - 六張 CEEP 平均圖（不畫標準差）
%   - 逐 seed 詳細結果 table
%   - 六種情境 summary table
%   - 六種情境橫向比較 table
%   - MAT 備份檔
%
% 資料夾結構：
%   本程式所在資料夾
%   ├─ batch_results
%   │  ├─ result_nWindSample_10_seed1.mat
%   │  └─ ...
%   ├─ wind_speed_2023_04_2024_03.xlsx
%   ├─ wind_direction_2023_04_2024_03.xlsx
%   ├─ wind_speed_2024_04_2025_03.xlsx
%   ├─ wind_direction_2024_04_2025_03.xlsx
%   ├─ wind_speed_2025_04_2026_03.xlsx
%   └─ wind_direction_2025_04_2026_03.xlsx
%
% 重要：
%   驗證資料即使涵蓋 2 年或 3 年，CEEP 的 annual energy
%   仍然以 8760 小時換算一年。

clear;
clc;
close all;


%% ============================================================
%  1. 使用者設定
% =============================================================

% 本程式所在資料夾
scriptFolder = fileparts(mfilename('fullpath'));

if isempty(scriptFolder)
    scriptFolder = pwd;
end

% 風資料放在本程式同一層
windDataFolder = scriptFolder;

% 最佳化結果放在本程式下一層 batch_results
optimizationResultFolder = fullfile(scriptFolder, 'batch_results');

% 驗證結果、六張圖、Excel、MAT、checkpoint
% 全部輸出到本程式所在資料夾
outputFolder = scriptFolder;

% 要驗證的 Training sample size
% sampleList = [10,20,30,40,50,60,70,80,90,100,110,120,130,140,150];
sampleList = [10];
% 70 個 seed
seedList = 1:100;

% 一年換算時數
operatingPeriodsPerYear = 8760;

% 圖中的 CEEP 放大倍率
ceepPlotScale = 1e7;


%% ============================================================
%  2. 檢查資料夾
% =============================================================

if ~isfolder(windDataFolder)
    error('找不到風資料夾：\n%s', windDataFolder);
end

if ~isfolder(optimizationResultFolder)
    error('找不到 batch_results 資料夾：\n%s', ...
        optimizationResultFolder);
end

if ~isfolder(outputFolder)
    mkdir(outputFolder);
end

fprintf('\n程式資料夾：%s\n', scriptFolder);
fprintf('風資料資料夾：%s\n', windDataFolder);
fprintf('最佳化結果資料夾：%s\n', optimizationResultFolder);
fprintf('驗證輸出資料夾：%s\n', outputFolder);


%% ============================================================
%  3. 讀取三個 4 月至隔年 3 月的資料檔
% =============================================================

periodLabels = [ ...
    "2023_04_2024_03", ...
    "2024_04_2025_03", ...
    "2025_04_2026_03" ...
];

periodDisplayNames = [ ...
    "2023.04-2024.03", ...
    "2024.04-2025.03", ...
    "2025.04-2026.03" ...
];

% 第一段包含 2024/02/29
expectedPeriodCounts = [8784, 8760, 8760];

nPeriod = numel(periodLabels);
periodData = struct([]);

fprintf('\n');
fprintf('============================================================\n');
fprintf('開始讀取三個期間的風資料\n');
fprintf('============================================================\n');

for p = 1:nPeriod

    periodLabel = periodLabels(p);

    speedFile = fullfile( ...
        windDataFolder, ...
        sprintf('wind_speed_%s.xlsx', char(periodLabel)));

    directionFile = fullfile( ...
        windDataFolder, ...
        sprintf('wind_direction_%s.xlsx', char(periodLabel)));

    [wdPeriod, wsPeriod] = readOneWindPeriod( ...
        directionFile, ...
        speedFile, ...
        periodDisplayNames(p));

    actualCount = numel(wsPeriod);

    if actualCount ~= expectedPeriodCounts(p)
        warning( ...
            ['%s 的實際筆數是 %d，預期是 %d。' ...
             '程式仍會使用實際讀到的資料。'], ...
            periodDisplayNames(p), ...
            actualCount, ...
            expectedPeriodCounts(p));
    end

    periodData(p).Label = periodLabel;
    periodData(p).DisplayName = periodDisplayNames(p);
    periodData(p).wd = wdPeriod;
    periodData(p).ws = wsPeriod;
    periodData(p).NumberOfSamples = actualCount;
    periodData(p).ExpectedNumberOfSamples = expectedPeriodCounts(p);
    periodData(p).DirectionFile = string(directionFile);
    periodData(p).SpeedFile = string(speedFile);

end

periodInfo = table( ...
    periodLabels(:), ...
    periodDisplayNames(:), ...
    reshape([periodData.NumberOfSamples], [], 1), ...
    expectedPeriodCounts(:), ...
    string({periodData.DirectionFile})', ...
    string({periodData.SpeedFile})', ...
    'VariableNames', { ...
        'PeriodID', ...
        'PeriodDisplayName', ...
        'ActualNumberOfSamples', ...
        'ExpectedNumberOfSamples', ...
        'DirectionFile', ...
        'SpeedFile'});

fprintf('\n三個基本期間資料：\n');
disp(periodInfo);


%% ============================================================
%  4. 建立三種驗證資料情境
% =============================================================

validationScenarios = struct([]);

% 情境 1：三年
validationScenarios(1).Order = 1;
validationScenarios(1).ID = "2023_04_2026_03";
validationScenarios(1).DisplayName = "2023.04-2026.03";
validationScenarios(1).PeriodIndices = [1, 2, 3];
validationScenarios(1).wd = [ ...
    periodData(1).wd, ...
    periodData(2).wd, ...
    periodData(3).wd];
validationScenarios(1).ws = [ ...
    periodData(1).ws, ...
    periodData(2).ws, ...
    periodData(3).ws];

% 情境 2：後兩年
validationScenarios(2).Order = 2;
validationScenarios(2).ID = "2024_04_2026_03";
validationScenarios(2).DisplayName = "2024.04-2026.03";
validationScenarios(2).PeriodIndices = [2, 3];
validationScenarios(2).wd = [ ...
    periodData(2).wd, ...
    periodData(3).wd];
validationScenarios(2).ws = [ ...
    periodData(2).ws, ...
    periodData(3).ws];

% 情境 3：最後一年
validationScenarios(3).Order = 3;
validationScenarios(3).ID = "2025_04_2026_03";
validationScenarios(3).DisplayName = "2025.04-2026.03";
validationScenarios(3).PeriodIndices = 3;
validationScenarios(3).wd = periodData(3).wd;
validationScenarios(3).ws = periodData(3).ws;

nScenario = numel(validationScenarios);

scenarioID = strings(nScenario, 1);
scenarioDisplayName = strings(nScenario, 1);
scenarioSampleCount = zeros(nScenario, 1);
scenarioPeriodCount = zeros(nScenario, 1);

for s = 1:nScenario

    validationScenarios(s).wd = validationScenarios(s).wd(:)';
    validationScenarios(s).ws = validationScenarios(s).ws(:)';

    if ~isequal( ...
            size(validationScenarios(s).wd), ...
            size(validationScenarios(s).ws))

        error('情境 %s 的風向與風速尺寸不同。', ...
            validationScenarios(s).DisplayName);
    end

    validationScenarios(s).NumberOfSamples = ...
        numel(validationScenarios(s).ws);

    scenarioID(s) = validationScenarios(s).ID;
    scenarioDisplayName(s) = validationScenarios(s).DisplayName;
    scenarioSampleCount(s) = ...
        validationScenarios(s).NumberOfSamples;
    scenarioPeriodCount(s) = ...
        numel(validationScenarios(s).PeriodIndices);

end

scenarioInfo = table( ...
    (1:nScenario)', ...
    scenarioID, ...
    scenarioDisplayName, ...
    scenarioPeriodCount, ...
    scenarioSampleCount, ...
    'VariableNames', { ...
        'ScenarioOrder', ...
        'ScenarioID', ...
        'ValidationPeriod', ...
        'NumberOfBasicPeriods', ...
        'ValidationSampleSize'});

fprintf('\n三種驗證情境：\n');
disp(scenarioInfo);


%% ============================================================
%  5. 建立逐 seed 結果 table
% =============================================================

allSeedResults = table();

% Stage 2 放前面，符合指定的六種情境順序
stageList = ["Stage2", "Stage1"];

expectedTotalLayouts = ...
    numel(sampleList) * numel(seedList);

expectedTotalEvaluations = ...
    expectedTotalLayouts * nScenario * numel(stageList);

fprintf('\n');
fprintf('============================================================\n');
fprintf('準備開始驗證\n');
fprintf('Training sample size 數量：%d\n', numel(sampleList));
fprintf('Seed 數量：%d\n', numel(seedList));
fprintf('最佳化 layout 數量上限：%d\n', expectedTotalLayouts);
fprintf('CEEP 評估次數上限：%d\n', expectedTotalEvaluations);
fprintf('============================================================\n');


%% ============================================================
%  6. 逐一讀取最佳化結果，跑六種驗證
% =============================================================

for k = 1:numel(sampleList)

    nWindSample = sampleList(k);

    fprintf('\n');
    fprintf('############################################################\n');
    fprintf('開始 Training sample size = %d\n', nWindSample);
    fprintf('############################################################\n');

    for r = 1:numel(seedList)

        seedIndex = seedList(r);

        resultFile = fullfile( ...
            optimizationResultFolder, ...
            sprintf( ...
                'result_nWindSample_%d_seed%d.mat', ...
                nWindSample, ...
                seedIndex));

        if ~isfile(resultFile)
            warning('找不到結果檔案，跳過：%s', resultFile);
            continue;
        end

        data = load(resultFile);

        if ~isfield(data, 'results')
            warning('檔案中沒有 results，跳過：%s', resultFile);
            continue;
        end

        results = data.results;

        requiredFields = { ...
            'params', ...
            'terrain', ...
            'xBestBinary', ...
            'xBestContinuous', ...
            'detailsLevel1', ...
            'detailsLevel2'};

        missingResultField = false;

        for f = 1:numel(requiredFields)

            if ~isfield(results, requiredFields{f})
                warning( ...
                    '結果檔案缺少 results.%s，跳過：%s', ...
                    requiredFields{f}, ...
                    resultFile);

                missingResultField = true;
                break;
            end

        end

        if missingResultField
            continue;
        end

        fprintf('\n------------------------------------------------------------\n');
        fprintf('nWindSample = %d，seed = %d\n', ...
            nWindSample, seedIndex);

        paramsBase = results.params;
        terrainBase = results.terrain;

        % 驗證固定 layout，不使用訓練時建立的 cache / wake table
        if isfield(paramsBase, 'useLayoutCache')
            paramsBase.useLayoutCache = false;
        end

        if isfield(paramsBase, 'useWakePrecompute')
            paramsBase.useWakePrecompute = false;
        end

        if isfield(terrainBase, 'wakeTable')
            terrainBase = rmfield(terrainBase, 'wakeTable');
        end

        for s = 1:nScenario

            scenario = validationScenarios(s);

            params = paramsBase;
            terrain = terrainBase;

            params.nWindSample = scenario.NumberOfSamples;
            params.operatingPeriodsPerYear = ...
                operatingPeriodsPerYear;

            fprintf('  驗證期間：%s，樣本數：%d\n', ...
                scenario.DisplayName, ...
                scenario.NumberOfSamples);

            %% ------------------------------------------------
            %  Stage 2：連續座標 layout
            % -------------------------------------------------

            stage2Timer = tic;

            try

                [stage2CEEP, stage2Details] = ...
                    evaluateWindFarmContinuous( ...
                        results.xBestContinuous, ...
                        scenario.wd, ...
                        scenario.ws, ...
                        terrain, ...
                        params);

                stage2Time = toc(stage2Timer);

                if ~isfinite(stage2CEEP)
                    error('Stage 2 CEEP 不是有限值。');
                end

                stage2Row = makeResultRow( ...
                    1, ...
                    "Stage2", ...
                    scenario, ...
                    nWindSample, ...
                    seedIndex, ...
                    results.detailsLevel2, ...
                    stage2Details, ...
                    stage2CEEP, ...
                    stage2Time, ...
                    resultFile, ...
                    "success", ...
                    "");

                fprintf('    Stage 2 CEEP = %.12e\n', stage2CEEP);

            catch ME

                stage2Time = toc(stage2Timer);

                warning( ...
                    ['Stage 2 驗證失敗：nWindSample=%d, seed=%d, ' ...
                     '期間=%s，原因：%s'], ...
                    nWindSample, ...
                    seedIndex, ...
                    scenario.DisplayName, ...
                    ME.message);

                stage2Row = makeResultRow( ...
                    1, ...
                    "Stage2", ...
                    scenario, ...
                    nWindSample, ...
                    seedIndex, ...
                    results.detailsLevel2, ...
                    [], ...
                    NaN, ...
                    stage2Time, ...
                    resultFile, ...
                    "failed", ...
                    string(ME.message));

            end

            allSeedResults = [allSeedResults; stage2Row]; %#ok<AGROW>

            %% ------------------------------------------------
            %  Stage 1：binary layout
            % -------------------------------------------------

            stage1Timer = tic;

            try

                [stage1CEEP, ~, stage1Details] = ...
                    evaluateWindFarmBinary( ...
                        results.xBestBinary, ...
                        scenario.wd, ...
                        scenario.ws, ...
                        terrain, ...
                        params);

                stage1Time = toc(stage1Timer);

                if ~isfinite(stage1CEEP)
                    error('Stage 1 CEEP 不是有限值。');
                end

                stage1Row = makeResultRow( ...
                    2, ...
                    "Stage1", ...
                    scenario, ...
                    nWindSample, ...
                    seedIndex, ...
                    results.detailsLevel1, ...
                    stage1Details, ...
                    stage1CEEP, ...
                    stage1Time, ...
                    resultFile, ...
                    "success", ...
                    "");

                fprintf('    Stage 1 CEEP = %.12e\n', stage1CEEP);

            catch ME

                stage1Time = toc(stage1Timer);

                warning( ...
                    ['Stage 1 驗證失敗：nWindSample=%d, seed=%d, ' ...
                     '期間=%s，原因：%s'], ...
                    nWindSample, ...
                    seedIndex, ...
                    scenario.DisplayName, ...
                    ME.message);

                stage1Row = makeResultRow( ...
                    2, ...
                    "Stage1", ...
                    scenario, ...
                    nWindSample, ...
                    seedIndex, ...
                    results.detailsLevel1, ...
                    [], ...
                    NaN, ...
                    stage1Time, ...
                    resultFile, ...
                    "failed", ...
                    string(ME.message));

            end

            allSeedResults = [allSeedResults; stage1Row]; %#ok<AGROW>

        end

    end

    % 每完成一個 Training sample size 就儲存 checkpoint
    checkpointFile = fullfile( ...
        outputFolder, ...
        'validation_six_scenarios_checkpoint.mat');

    save(checkpointFile, ...
        'allSeedResults', ...
        'periodInfo', ...
        'scenarioInfo', ...
        'sampleList', ...
        'seedList');

    fprintf('\n已儲存 checkpoint：%s\n', checkpointFile);

end


%% ============================================================
%  7. 檢查與排序逐 seed 結果
% =============================================================

if isempty(allSeedResults)
    error('沒有產生任何驗證結果。');
end

allSeedResults = sortrows( ...
    allSeedResults, ...
    { ...
        'StageOrder', ...
        'ScenarioOrder', ...
        'TrainingSampleSize', ...
        'SeedIndex'});


%% ============================================================
%  8. 建立六種情境的 summary table
% =============================================================

summaryTable = table();

for stageIndex = 1:numel(stageList)

    currentStage = stageList(stageIndex);

    for s = 1:nScenario

        scenario = validationScenarios(s);

        for k = 1:numel(sampleList)

            nWindSample = sampleList(k);

            idxAll = ...
                allSeedResults.Stage == currentStage & ...
                allSeedResults.ScenarioID == scenario.ID & ...
                allSeedResults.TrainingSampleSize == nWindSample;

            currentRowsAll = allSeedResults(idxAll, :);

            idxSuccess = ...
                currentRowsAll.Status == "success" & ...
                isfinite(currentRowsAll.ValidationCEEP);

            currentRows = currentRowsAll(idxSuccess, :);

            summaryRow = table();
            summaryRow.StageOrder = stageIndex;
            summaryRow.Stage = currentStage;
            summaryRow.ScenarioOrder = scenario.Order;
            summaryRow.ScenarioID = scenario.ID;
            summaryRow.ValidationPeriod = scenario.DisplayName;
            summaryRow.ValidationSampleSize = ...
                scenario.NumberOfSamples;
            summaryRow.TrainingSampleSize = nWindSample;
            summaryRow.ExpectedSeedCount = numel(seedList);
            summaryRow.SuccessfulSeedCount = height(currentRows);
            summaryRow.FailedSeedCount = ...
                sum(currentRowsAll.Status == "failed");
            summaryRow.MissingSeedCount = ...
                numel(seedList) - height(currentRowsAll);

            if isempty(currentRows)

                summaryRow.MeanCEEP = NaN;
                summaryRow.StdCEEP = NaN;
                summaryRow.MinCEEP = NaN;
                summaryRow.MaxCEEP = NaN;
                summaryRow.MeanAnnualEnergy = NaN;
                summaryRow.StdAnnualEnergy = NaN;
                summaryRow.MeanNumberOfTurbines = NaN;
                summaryRow.StdNumberOfTurbines = NaN;
                summaryRow.MeanCost = NaN;
                summaryRow.MeanValidationTimeSeconds = NaN;
                summaryRow.TotalValidationTimeSeconds = NaN;

            else

                summaryRow.MeanCEEP = ...
                    mean(currentRows.ValidationCEEP, 'omitnan');

                summaryRow.StdCEEP = ...
                    std(currentRows.ValidationCEEP, 'omitnan');

                summaryRow.MinCEEP = ...
                    min(currentRows.ValidationCEEP);

                summaryRow.MaxCEEP = ...
                    max(currentRows.ValidationCEEP);

                summaryRow.MeanAnnualEnergy = ...
                    mean(currentRows.ValidationAnnualEnergy, 'omitnan');

                summaryRow.StdAnnualEnergy = ...
                    std(currentRows.ValidationAnnualEnergy, 'omitnan');

                summaryRow.MeanNumberOfTurbines = ...
                    mean(currentRows.ValidationNumberOfTurbines, 'omitnan');

                summaryRow.StdNumberOfTurbines = ...
                    std(currentRows.ValidationNumberOfTurbines, 'omitnan');

                summaryRow.MeanCost = ...
                    mean(currentRows.ValidationCost, 'omitnan');

                summaryRow.MeanValidationTimeSeconds = ...
                    mean(currentRows.ValidationTimeSeconds, 'omitnan');

                summaryRow.TotalValidationTimeSeconds = ...
                    sum(currentRows.ValidationTimeSeconds, 'omitnan');

            end

            summaryTable = [summaryTable; summaryRow]; %#ok<AGROW>

        end

    end

end

summaryTable = sortrows( ...
    summaryTable, ...
    {'StageOrder', 'ScenarioOrder', 'TrainingSampleSize'});


% 若不是每一組都有完整 70 seed，明確顯示警告
incompleteSummary = summaryTable.SuccessfulSeedCount ~= numel(seedList);

if any(incompleteSummary)
    warning( ...
        ['部分 Stage / 期間 / Training sample size 沒有完整 %d 個成功 seed。' ...
         '請查看 Summary 工作表中的 SuccessfulSeedCount、' ...
         'FailedSeedCount 與 MissingSeedCount。'], ...
        numel(seedList));
end

%% ============================================================
%  9. 建立橫向比較 table
% =============================================================

comparisonTable = table( ...
    sampleList(:), ...
    'VariableNames', {'TrainingSampleSize'});

for stageIndex = 1:numel(stageList)

    currentStage = stageList(stageIndex);

    for s = 1:nScenario

        scenario = validationScenarios(s);

        meanValues = nan(numel(sampleList), 1);
        stdValues = nan(numel(sampleList), 1);
        seedCounts = zeros(numel(sampleList), 1);

        for k = 1:numel(sampleList)

            idx = ...
                summaryTable.Stage == currentStage & ...
                summaryTable.ScenarioID == scenario.ID & ...
                summaryTable.TrainingSampleSize == sampleList(k);

            if any(idx)
                meanValues(k) = summaryTable.MeanCEEP(idx);
                stdValues(k) = summaryTable.StdCEEP(idx);
                seedCounts(k) = summaryTable.SuccessfulSeedCount(idx);
            end

        end

        baseName = sprintf( ...
            '%s_%s', ...
            char(currentStage), ...
            char(scenario.ID));

        meanName = matlab.lang.makeValidName( ...
            sprintf('%s_MeanCEEP', baseName));

        stdName = matlab.lang.makeValidName( ...
            sprintf('%s_StdCEEP', baseName));

        countName = matlab.lang.makeValidName( ...
            sprintf('%s_SeedCount', baseName));

        comparisonTable.(meanName) = meanValues;
        comparisonTable.(stdName) = stdValues;
        comparisonTable.(countName) = seedCounts;

    end

end


%% ============================================================
%  10. 輸出 Excel 與 MAT
% =============================================================

outputExcelFile = fullfile( ...
    outputFolder, ...
    'validation_six_stage_period_scenarios.xlsx');

outputMatFile = fullfile( ...
    outputFolder, ...
    'validation_six_stage_period_scenarios.mat');

if isfile(outputExcelFile)
    delete(outputExcelFile);
end

writetable( ...
    comparisonTable, ...
    outputExcelFile, ...
    'Sheet', 'Comparison');

writetable( ...
    summaryTable, ...
    outputExcelFile, ...
    'Sheet', 'Summary');

writetable( ...
    allSeedResults, ...
    outputExcelFile, ...
    'Sheet', 'AllSeedResults');

writetable( ...
    scenarioInfo, ...
    outputExcelFile, ...
    'Sheet', 'ScenarioInfo');

writetable( ...
    periodInfo, ...
    outputExcelFile, ...
    'Sheet', 'PeriodInfo');

save( ...
    outputMatFile, ...
    'allSeedResults', ...
    'summaryTable', ...
    'comparisonTable', ...
    'scenarioInfo', ...
    'periodInfo', ...
    'sampleList', ...
    'seedList', ...
    'operatingPeriodsPerYear');

fprintf('\n');
fprintf('============================================================\n');
fprintf('Table 與 MAT 已輸出\n');
fprintf('Excel：%s\n', outputExcelFile);
fprintf('MAT：%s\n', outputMatFile);
fprintf('============================================================\n');


%% ============================================================
%  11. 畫六張 CEEP 平均圖（不畫標準差）
% =============================================================

plotInfo = table();

for stageIndex = 1:numel(stageList)

    currentStage = stageList(stageIndex);

    for s = 1:nScenario

        scenario = validationScenarios(s);

        idx = ...
            summaryTable.Stage == currentStage & ...
            summaryTable.ScenarioID == scenario.ID;

        currentSummary = summaryTable(idx, :);
        currentSummary = sortrows( ...
            currentSummary, ...
            'TrainingSampleSize');

        x = currentSummary.TrainingSampleSize;
        yMean = currentSummary.MeanCEEP * ceepPlotScale;

        fig = figure('Visible', 'off');

        plot( ...
            x, ...
            yMean, ...
            '-o', ...
            'LineWidth', 1.5, ...
            'MarkerSize', 6);

        grid on;
        box on;

        xlabel('Training sample size');
        ylabel(sprintf('Mean validation CEEP \\times 10^{%d}', ...
            round(log10(ceepPlotScale))));

        title(sprintf( ...
            '%s CEEP, %s, mean across %d seeds', ...
            char(currentStage), ...
            char(scenario.DisplayName), ...
            numel(seedList)));

        plotFile = fullfile( ...
            outputFolder, ...
            sprintf( ...
                '%s_CEEP_%s_mean_%dseeds.png', ...
                lower(char(currentStage)), ...
                char(scenario.ID), ...
                numel(seedList)));

        saveas(fig, plotFile);
        close(fig);

        newPlotRow = table();
        newPlotRow.StageOrder = stageIndex;
        newPlotRow.Stage = currentStage;
        newPlotRow.ScenarioOrder = scenario.Order;
        newPlotRow.ValidationPeriod = scenario.DisplayName;
        newPlotRow.PlotFile = string(plotFile);

        plotInfo = [plotInfo; newPlotRow]; %#ok<AGROW>

        fprintf('已輸出圖：%s\n', plotFile);

    end

end

% 將圖檔清單也寫入同一份 Excel
writetable( ...
    plotInfo, ...
    outputExcelFile, ...
    'Sheet', 'PlotFiles');


%% ============================================================
%  12. 完成
% =============================================================

successfulCount = sum(allSeedResults.Status == "success");
failedCount = sum(allSeedResults.Status == "failed");

fprintf('\n');
fprintf('============================================================\n');
fprintf('六種 Stage / 驗證期間 CEEP 分析完成\n');
fprintf('============================================================\n');
fprintf('逐 seed 結果總列數：%d\n', height(allSeedResults));
fprintf('成功評估數：%d\n', successfulCount);
fprintf('失敗評估數：%d\n', failedCount);
fprintf('Summary 列數：%d\n', height(summaryTable));
fprintf('六張平均 CEEP 圖已存到：%s\n', outputFolder);
fprintf('結果 Excel：%s\n', outputExcelFile);
fprintf('============================================================\n');


%% ============================================================
%  Local functions
% =============================================================

function [wd, ws] = readOneWindPeriod( ...
    directionFile, speedFile, periodDisplayName)
% 讀取單一期間的一列風向與風速 Excel。

    fprintf('\n------------------------------------------------------------\n');
    fprintf('讀取期間：%s\n', periodDisplayName);
    fprintf('風向檔案：%s\n', directionFile);
    fprintf('風速檔案：%s\n', speedFile);

    if ~isfile(directionFile)
        error('找不到風向檔案：\n%s', directionFile);
    end

    if ~isfile(speedFile)
        error('找不到風速檔案：\n%s', speedFile);
    end

    wd = readmatrix(directionFile);
    ws = readmatrix(speedFile);

    if isempty(wd)
        error('%s 的風向檔案沒有資料。', periodDisplayName);
    end

    if isempty(ws)
        error('%s 的風速檔案沒有資料。', periodDisplayName);
    end

    wd = wd(:)';
    ws = ws(:)';

    if numel(wd) ~= numel(ws)
        error( ...
            '%s 的風向與風速筆數不同：風向 %d，風速 %d。', ...
            periodDisplayName, ...
            numel(wd), ...
            numel(ws));
    end

    validIndex = isfinite(wd) & isfinite(ws);
    invalidCount = sum(~validIndex);

    if invalidCount > 0
        warning('%s 同步移除 %d 筆 NaN 或 Inf。', ...
            periodDisplayName, invalidCount);
    end

    wd = wd(validIndex);
    ws = ws(validIndex);

    if any(ws < 0)
        error('%s 的風速資料中出現負值。', periodDisplayName);
    end

    wd = mod(wd, 360);

    fprintf('有效資料筆數：%d\n', numel(ws));

end


function row = makeResultRow( ...
    stageOrder, ...
    stageName, ...
    scenario, ...
    trainingSampleSize, ...
    seedIndex, ...
    trainingDetails, ...
    validationDetails, ...
    validationCEEP, ...
    validationTimeSeconds, ...
    resultFile, ...
    status, ...
    errorMessage)
% 建立一列逐 seed 結果。

    row = table();

    row.StageOrder = stageOrder;
    row.Stage = string(stageName);
    row.ScenarioOrder = scenario.Order;
    row.ScenarioID = string(scenario.ID);
    row.ValidationPeriod = string(scenario.DisplayName);
    row.ValidationSampleSize = scenario.NumberOfSamples;
    row.TrainingSampleSize = trainingSampleSize;
    row.SeedIndex = seedIndex;

    row.TrainingNumberOfTurbines = ...
        getDetailValue(trainingDetails, 'nTurbine');

    row.TrainingCEEP = ...
        getDetailValue(trainingDetails, 'CEEP');

    row.TrainingAnnualEnergy = ...
        getDetailValue(trainingDetails, 'annualEnergy');

    row.TrainingCost = ...
        getDetailValue(trainingDetails, 'cost');

    row.ValidationNumberOfTurbines = ...
        getDetailValue(validationDetails, 'nTurbine');

    row.ValidationCEEP = validationCEEP;

    row.ValidationAnnualEnergy = ...
        getDetailValue(validationDetails, 'annualEnergy');

    row.ValidationCost = ...
        getDetailValue(validationDetails, 'cost');

    row.ValidationTimeSeconds = validationTimeSeconds;
    row.ValidationTimeMinutes = validationTimeSeconds / 60;
    row.Status = string(status);
    row.ErrorMessage = string(errorMessage);
    row.ResultFile = string(resultFile);

end


function value = getDetailValue(details, fieldName)
% 安全取得 details 欄位；不存在時回傳 NaN。

    if isempty(details) || ~isstruct(details) || ...
            ~isfield(details, fieldName)
        value = NaN;
    else
        value = details.(fieldName);
    end

end
