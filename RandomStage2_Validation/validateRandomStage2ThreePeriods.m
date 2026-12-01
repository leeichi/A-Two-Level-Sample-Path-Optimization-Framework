%% validateRandomStage2ThreePeriods.m
%
% 驗證 Random initial layout + Stage 2 結果
% 在 1 年、2 年、3 年歷史風資料下的 validation CEEP。
%
% =============================================================
% Optimization results:
%
% batch_results_randomStage2_N35/
%
% result_N35_m10_windSeed1_layoutSeed1.mat
% result_N35_m10_windSeed2_layoutSeed1.mat
% ...
%
%
% =============================================================
% Three validation periods:
%
% 3-year:
%   2023.04 - 2026.03
%
% 2-year:
%   2024.04 - 2026.03
%
% 1-year:
%   2025.04 - 2026.03
%
%
% =============================================================
% Output levels:
%
% 1. AllValidationResults
%    每一筆：
%    m × windSeed × layoutSeed × validation period
%
% 2. LayoutMeanSummary
%    固定 layoutSeed，
%    對 100 個 wind seeds 取平均與標準差
%
% 3. OverallLayoutSummary
%    對 10 個 layout 的 mean 再取平均
%
%
% 重要：
% 即使 validation 使用 2 年或 3 年資料，
% annual energy 仍統一以 8760 小時年化。
%
% =============================================================


clear;
clc;
close all;


%% ============================================================
%% 1. 使用者設定
%% ============================================================

scriptFolder = fileparts(mfilename('fullpath'));

if isempty(scriptFolder)
    scriptFolder = pwd;
end


%% ------------------------------------------------------------
%% Optimization result folder
%% ------------------------------------------------------------

optimizationResultFolder = fullfile( ...
    scriptFolder, ...
    'batch_results_randomStage2_N35');


%% ------------------------------------------------------------
%% Wind validation data folder
%% ------------------------------------------------------------

% 如果 validation wind files 跟程式放同一層：
windDataFolder = scriptFolder;


%% ------------------------------------------------------------
%% Output folder
%% ------------------------------------------------------------

outputFolder = fullfile( ...
    scriptFolder, ...
    'validation_randomStage2_N35');

if ~exist(outputFolder, 'dir')
    mkdir(outputFolder);
end


%% ------------------------------------------------------------
%% Experiment settings
%% ------------------------------------------------------------

sampleList = [10, 50, 100, 150];

windSeedList = 1:100;

layoutSeedList = 1:10;

nTurbine = 35;


%% ------------------------------------------------------------
%% Annualization
%% ------------------------------------------------------------

operatingPeriodsPerYear = 8760;


%% ------------------------------------------------------------
%% Plot scale
%% ------------------------------------------------------------

ceepPlotScale = 1e7;


%% ============================================================
%% 2. 檢查資料夾
%% ============================================================

if ~isfolder(optimizationResultFolder)

    error( ...
        '找不到 optimization result folder：\n%s', ...
        optimizationResultFolder);

end


if ~isfolder(windDataFolder)

    error( ...
        '找不到 wind data folder：\n%s', ...
        windDataFolder);

end


fprintf('\n');
fprintf('============================================================\n');
fprintf('Random Stage 2 Validation\n');
fprintf('============================================================\n');

fprintf('Optimization results:\n%s\n\n', ...
    optimizationResultFolder);

fprintf('Wind data:\n%s\n\n', ...
    windDataFolder);

fprintf('Output:\n%s\n', ...
    outputFolder);

fprintf('============================================================\n');


%% ============================================================
%% 3. 讀取三個基本年度風資料
%% ============================================================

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


% 第一個年度包含 leap day
expectedPeriodCounts = [ ...
    8784, ...
    8760, ...
    8760];


nPeriod = numel(periodLabels);

periodData = struct([]);


fprintf('\n');
fprintf('============================================================\n');
fprintf('讀取 validation wind data\n');
fprintf('============================================================\n');


for p = 1:nPeriod

    periodLabel = periodLabels(p);


    speedFile = fullfile( ...
        windDataFolder, ...
        sprintf( ...
        'wind_speed_%s.xlsx', ...
        char(periodLabel)));


    directionFile = fullfile( ...
        windDataFolder, ...
        sprintf( ...
        'wind_direction_%s.xlsx', ...
        char(periodLabel)));


    [wdPeriod, wsPeriod] = ...
        readOneWindPeriod( ...
        directionFile, ...
        speedFile, ...
        periodDisplayNames(p));


    actualCount = ...
        numel(wsPeriod);


    if actualCount ~= expectedPeriodCounts(p)

        warning( ...
            ['%s 實際資料筆數 = %d，預期 = %d。\n' ...
             '程式仍使用實際資料。'], ...
             periodDisplayNames(p), ...
             actualCount, ...
             expectedPeriodCounts(p));

    end


    periodData(p).Label = ...
        periodLabel;

    periodData(p).DisplayName = ...
        periodDisplayNames(p);

    periodData(p).wd = ...
        wdPeriod;

    periodData(p).ws = ...
        wsPeriod;

    periodData(p).NumberOfSamples = ...
        actualCount;

    periodData(p).ExpectedNumberOfSamples = ...
        expectedPeriodCounts(p);

    periodData(p).DirectionFile = ...
        string(directionFile);

    periodData(p).SpeedFile = ...
        string(speedFile);

end


%% ============================================================
%% 4. 建立三種 validation scenarios
%% ============================================================

validationScenarios = struct([]);


%% ------------------------------------------------------------
%% Scenario 1: 3 years
%% ------------------------------------------------------------

validationScenarios(1).Order = 1;

validationScenarios(1).ID = ...
    "2023_04_2026_03";

validationScenarios(1).DisplayName = ...
    "2023.04-2026.03";

validationScenarios(1).NumberOfYears = ...
    3;

validationScenarios(1).wd = [ ...
    periodData(1).wd, ...
    periodData(2).wd, ...
    periodData(3).wd];

validationScenarios(1).ws = [ ...
    periodData(1).ws, ...
    periodData(2).ws, ...
    periodData(3).ws];


%% ------------------------------------------------------------
%% Scenario 2: 2 years
%% ------------------------------------------------------------

validationScenarios(2).Order = 2;

validationScenarios(2).ID = ...
    "2024_04_2026_03";

validationScenarios(2).DisplayName = ...
    "2024.04-2026.03";

validationScenarios(2).NumberOfYears = ...
    2;

validationScenarios(2).wd = [ ...
    periodData(2).wd, ...
    periodData(3).wd];

validationScenarios(2).ws = [ ...
    periodData(2).ws, ...
    periodData(3).ws];


%% ------------------------------------------------------------
%% Scenario 3: 1 year
%% ------------------------------------------------------------

validationScenarios(3).Order = 3;

validationScenarios(3).ID = ...
    "2025_04_2026_03";

validationScenarios(3).DisplayName = ...
    "2025.04-2026.03";

validationScenarios(3).NumberOfYears = ...
    1;

validationScenarios(3).wd = ...
    periodData(3).wd;

validationScenarios(3).ws = ...
    periodData(3).ws;


%% ------------------------------------------------------------
%% Standardize shape
%% ------------------------------------------------------------

nScenario = ...
    numel(validationScenarios);


for s = 1:nScenario

    validationScenarios(s).wd = ...
        validationScenarios(s).wd(:)';

    validationScenarios(s).ws = ...
        validationScenarios(s).ws(:)';


    if ~isequal( ...
            size(validationScenarios(s).wd), ...
            size(validationScenarios(s).ws))

        error( ...
            'Validation period %s 的 wd/ws size 不一致。', ...
            validationScenarios(s).DisplayName);

    end


    validationScenarios(s).NumberOfSamples = ...
        numel(validationScenarios(s).ws);

end


%% ============================================================
%% 5. Scenario information table
%% ============================================================

scenarioInfo = table();


for s = 1:nScenario

    newRow = table();

    newRow.ScenarioOrder = ...
        validationScenarios(s).Order;

    newRow.ScenarioID = ...
        validationScenarios(s).ID;

    newRow.ValidationPeriod = ...
        validationScenarios(s).DisplayName;

    newRow.NumberOfYears = ...
        validationScenarios(s).NumberOfYears;

    newRow.ValidationSampleSize = ...
        validationScenarios(s).NumberOfSamples;


    scenarioInfo = ...
        [scenarioInfo; newRow];

end


fprintf('\nValidation scenarios:\n');

disp(scenarioInfo);


%% ============================================================
%% 6. 初始化逐筆結果
%% ============================================================

allValidationResults = table();


expectedOptimizationLayouts = ...
    numel(sampleList) ...
    * numel(windSeedList) ...
    * numel(layoutSeedList);


expectedValidationEvaluations = ...
    expectedOptimizationLayouts ...
    * nScenario;


fprintf('\n');
fprintf('============================================================\n');
fprintf('準備開始 validation\n');
fprintf('============================================================\n');

fprintf('Training sample sizes : %d\n', ...
    numel(sampleList));

fprintf('Wind seeds            : %d\n', ...
    numel(windSeedList));

fprintf('Layout seeds          : %d\n', ...
    numel(layoutSeedList));

fprintf('Optimization layouts  : %d\n', ...
    expectedOptimizationLayouts);

fprintf('Validation evaluations: %d\n', ...
    expectedValidationEvaluations);

fprintf('============================================================\n');


%% ============================================================
%% 7. 逐一讀取 Stage 2 結果並 validation
%% ============================================================

currentEvaluation = 0;


for k = 1:numel(sampleList)

    nWindSample = ...
        sampleList(k);


    fprintf('\n');
    fprintf('############################################################\n');
    fprintf('Training m = %d\n', nWindSample);
    fprintf('############################################################\n');


    for l = 1:numel(layoutSeedList)

        layoutSeed = ...
            layoutSeedList(l);


        fprintf('\n');
        fprintf('============================================================\n');
        fprintf('Layout seed = %d\n', layoutSeed);
        fprintf('============================================================\n');


        for w = 1:numel(windSeedList)

            windSeed = ...
                windSeedList(w);


            %% ------------------------------------------------
            %% Optimization result filename
            %% ------------------------------------------------

            resultFile = fullfile( ...
                optimizationResultFolder, ...
                sprintf( ...
                'result_N%d_m%d_windSeed%d_layoutSeed%d.mat', ...
                nTurbine, ...
                nWindSample, ...
                windSeed, ...
                layoutSeed));


            %% ------------------------------------------------
            %% Missing file
            %% ------------------------------------------------

            if ~isfile(resultFile)

                warning( ...
                    ['找不到 optimization result：' ...
                     'm=%d, windSeed=%d, layoutSeed=%d'], ...
                     nWindSample, ...
                     windSeed, ...
                     layoutSeed);


                for s = 1:nScenario

                    scenario = ...
                        validationScenarios(s);


                    failedRow = ...
                        makeValidationRow( ...
                        scenario, ...
                        nWindSample, ...
                        windSeed, ...
                        layoutSeed, ...
                        nTurbine, ...
                        [], ...
                        [], ...
                        NaN, ...
                        NaN, ...
                        resultFile, ...
                        "missing", ...
                        "Optimization result file not found.");


                    allValidationResults = ...
                        [allValidationResults; failedRow];

                end


                continue;

            end


            %% ------------------------------------------------
            %% Load result
            %% ------------------------------------------------

            data = ...
                load(resultFile);


            if ~isfield(data, 'results')

                warning( ...
                    '檔案沒有 results：%s', ...
                    resultFile);

                continue;

            end


            results = ...
                data.results;


            %% ------------------------------------------------
            %% Required fields
            %% ------------------------------------------------

            requiredFields = { ...
                'params', ...
                'terrain', ...
                'xBestContinuous', ...
                'detailsLevel2'};


            missingField = false;


            for f = 1:numel(requiredFields)

                if ~isfield( ...
                        results, ...
                        requiredFields{f})

                    warning( ...
                        '缺少 results.%s：%s', ...
                        requiredFields{f}, ...
                        resultFile);

                    missingField = true;

                    break;

                end

            end


            if missingField
                continue;
            end


            %% ------------------------------------------------
            %% Base parameters
            %% ------------------------------------------------

            paramsBase = ...
                results.params;

            terrainBase = ...
                results.terrain;


            % validation 不使用 training cache
            if isfield( ...
                    paramsBase, ...
                    'useLayoutCache')

                paramsBase.useLayoutCache = ...
                    false;

            end


            if isfield( ...
                    paramsBase, ...
                    'useWakePrecompute')

                paramsBase.useWakePrecompute = ...
                    false;

            end


            if isfield( ...
                    terrainBase, ...
                    'wakeTable')

                terrainBase = ...
                    rmfield( ...
                    terrainBase, ...
                    'wakeTable');

            end


            %% =================================================
            %% 3 validation periods
            %% =================================================

            for s = 1:nScenario

                currentEvaluation = ...
                    currentEvaluation + 1;


                scenario = ...
                    validationScenarios(s);


                params = ...
                    paramsBase;

                terrain = ...
                    terrainBase;


                params.nWindSample = ...
                    scenario.NumberOfSamples;

                params.operatingPeriodsPerYear = ...
                    operatingPeriodsPerYear;


                validationTimer = ...
                    tic;


                try

                    %% ----------------------------------------
                    %% Evaluate fixed final Stage 2 layout
                    %% ----------------------------------------

                    [validationCEEP, validationDetails] = ...
                        evaluateWindFarmContinuous( ...
                        results.xBestContinuous, ...
                        scenario.wd, ...
                        scenario.ws, ...
                        terrain, ...
                        params);


                    validationTime = ...
                        toc(validationTimer);


                    if ~isfinite(validationCEEP)

                        error( ...
                            'Validation CEEP is not finite.');

                    end


                    validationRow = ...
                        makeValidationRow( ...
                        scenario, ...
                        nWindSample, ...
                        windSeed, ...
                        layoutSeed, ...
                        nTurbine, ...
                        results.detailsLevel2, ...
                        validationDetails, ...
                        validationCEEP, ...
                        validationTime, ...
                        resultFile, ...
                        "success", ...
                        "");


                catch ME

                    validationTime = ...
                        toc(validationTimer);


                    warning( ...
                        ['Validation failed: ' ...
                         'm=%d windSeed=%d layoutSeed=%d period=%s\n%s'], ...
                         nWindSample, ...
                         windSeed, ...
                         layoutSeed, ...
                         scenario.DisplayName, ...
                         ME.message);


                    validationRow = ...
                        makeValidationRow( ...
                        scenario, ...
                        nWindSample, ...
                        windSeed, ...
                        layoutSeed, ...
                        nTurbine, ...
                        results.detailsLevel2, ...
                        [], ...
                        NaN, ...
                        validationTime, ...
                        resultFile, ...
                        "failed", ...
                        string(ME.message));

                end


                allValidationResults = ...
                    [allValidationResults; validationRow];


                fprintf( ...
                    ['[%d/%d] m=%d wind=%d layout=%d %s ' ...
                     'CEEP=%.12e\n'], ...
                     currentEvaluation, ...
                     expectedValidationEvaluations, ...
                     nWindSample, ...
                     windSeed, ...
                     layoutSeed, ...
                     scenario.DisplayName, ...
                     validationRow.ValidationCEEP);

            end

        end


        %% =====================================================
        %% 每完成一個 layout seed 就存 checkpoint
        %% =====================================================

        checkpointFile = ...
            fullfile( ...
            outputFolder, ...
            'validation_randomStage2_checkpoint.mat');


        save( ...
            checkpointFile, ...
            'allValidationResults', ...
            'scenarioInfo', ...
            'sampleList', ...
            'windSeedList', ...
            'layoutSeedList', ...
            'nTurbine', ...
            'operatingPeriodsPerYear', ...
            '-v7.3');


        fprintf( ...
            '\nCheckpoint saved after layout seed %d\n', ...
            layoutSeed);

    end

end


%% ============================================================
%% 8. 排序逐筆結果
%% ============================================================

if isempty(allValidationResults)

    error( ...
        '沒有產生任何 validation result。');

end


allValidationResults = ...
    sortrows( ...
    allValidationResults, ...
    { ...
    'ScenarioOrder', ...
    'TrainingSampleSize', ...
    'LayoutSeed', ...
    'WindSeed' ...
    });


%% ============================================================
%% 9. 建立 Layout Mean Summary
%%
%% 固定：
%% validation period + m + layout seed
%%
%% 對 100 wind seeds 平均
%% ============================================================

layoutMeanSummary = table();


for s = 1:nScenario

    scenario = ...
        validationScenarios(s);


    for k = 1:numel(sampleList)

        nWindSample = ...
            sampleList(k);


        for l = 1:numel(layoutSeedList)

            layoutSeed = ...
                layoutSeedList(l);


            idxAll = ...
                allValidationResults.ScenarioID == scenario.ID & ...
                allValidationResults.TrainingSampleSize == nWindSample & ...
                allValidationResults.LayoutSeed == layoutSeed;


            currentRowsAll = ...
                allValidationResults(idxAll, :);


            idxSuccess = ...
                currentRowsAll.Status == "success" & ...
                isfinite(currentRowsAll.ValidationCEEP);


            currentRows = ...
                currentRowsAll(idxSuccess, :);


            newRow = table();


            newRow.ScenarioOrder = ...
                scenario.Order;

            newRow.ScenarioID = ...
                scenario.ID;

            newRow.ValidationPeriod = ...
                scenario.DisplayName;

            newRow.ValidationSampleSize = ...
                scenario.NumberOfSamples;

            newRow.TrainingSampleSize = ...
                nWindSample;

            newRow.LayoutSeed = ...
                layoutSeed;

            newRow.ExpectedWindSeedCount = ...
                numel(windSeedList);

            newRow.SuccessfulWindSeedCount = ...
                height(currentRows);

            newRow.FailedWindSeedCount = ...
                sum(currentRowsAll.Status == "failed");

            newRow.MissingWindSeedCount = ...
                sum(currentRowsAll.Status == "missing");


            if isempty(currentRows)

                newRow.MeanCEEP = NaN;
                newRow.StdCEEP = NaN;

                newRow.MinCEEP = NaN;
                newRow.MaxCEEP = NaN;

                newRow.MeanAnnualEnergy = NaN;
                newRow.StdAnnualEnergy = NaN;

                newRow.MeanCost = NaN;

                newRow.MeanValidationTimeSeconds = NaN;

            else

                newRow.MeanCEEP = ...
                    mean( ...
                    currentRows.ValidationCEEP, ...
                    'omitnan');


                newRow.StdCEEP = ...
                    std( ...
                    currentRows.ValidationCEEP, ...
                    'omitnan');


                newRow.MinCEEP = ...
                    min( ...
                    currentRows.ValidationCEEP);


                newRow.MaxCEEP = ...
                    max( ...
                    currentRows.ValidationCEEP);


                newRow.MeanAnnualEnergy = ...
                    mean( ...
                    currentRows.ValidationAnnualEnergy, ...
                    'omitnan');


                newRow.StdAnnualEnergy = ...
                    std( ...
                    currentRows.ValidationAnnualEnergy, ...
                    'omitnan');


                newRow.MeanCost = ...
                    mean( ...
                    currentRows.ValidationCost, ...
                    'omitnan');


                newRow.MeanValidationTimeSeconds = ...
                    mean( ...
                    currentRows.ValidationTimeSeconds, ...
                    'omitnan');

            end


            layoutMeanSummary = ...
                [layoutMeanSummary; newRow];

        end

    end

end


layoutMeanSummary = ...
    sortrows( ...
    layoutMeanSummary, ...
    { ...
    'ScenarioOrder', ...
    'LayoutSeed', ...
    'TrainingSampleSize' ...
    });


%% ============================================================
%% 10. 建立 Overall Layout Summary
%%
%% 先對每個 layout 做 100 wind seeds mean，
%% 再將 10 個 layout mean 做平均
%%
%% ============================================================

overallLayoutSummary = table();


for s = 1:nScenario

    scenario = ...
        validationScenarios(s);


    for k = 1:numel(sampleList)

        nWindSample = ...
            sampleList(k);


        idx = ...
            layoutMeanSummary.ScenarioID == scenario.ID & ...
            layoutMeanSummary.TrainingSampleSize == nWindSample & ...
            isfinite(layoutMeanSummary.MeanCEEP);


        currentLayouts = ...
            layoutMeanSummary(idx, :);


        newRow = table();


        newRow.ScenarioOrder = ...
            scenario.Order;

        newRow.ScenarioID = ...
            scenario.ID;

        newRow.ValidationPeriod = ...
            scenario.DisplayName;

        newRow.ValidationSampleSize = ...
            scenario.NumberOfSamples;

        newRow.TrainingSampleSize = ...
            nWindSample;

        newRow.ExpectedLayoutCount = ...
            numel(layoutSeedList);

        newRow.SuccessfulLayoutCount = ...
            height(currentLayouts);


        if isempty(currentLayouts)

            newRow.MeanCEEP_AcrossLayouts = NaN;

            newRow.StdCEEP_AcrossLayouts = NaN;

            newRow.MinLayoutMeanCEEP = NaN;

            newRow.MaxLayoutMeanCEEP = NaN;

            newRow.MeanAnnualEnergy_AcrossLayouts = NaN;

            newRow.StdAnnualEnergy_AcrossLayouts = NaN;

        else

            newRow.MeanCEEP_AcrossLayouts = ...
                mean( ...
                currentLayouts.MeanCEEP, ...
                'omitnan');


            newRow.StdCEEP_AcrossLayouts = ...
                std( ...
                currentLayouts.MeanCEEP, ...
                'omitnan');


            newRow.MinLayoutMeanCEEP = ...
                min( ...
                currentLayouts.MeanCEEP);


            newRow.MaxLayoutMeanCEEP = ...
                max( ...
                currentLayouts.MeanCEEP);


            newRow.MeanAnnualEnergy_AcrossLayouts = ...
                mean( ...
                currentLayouts.MeanAnnualEnergy, ...
                'omitnan');


            newRow.StdAnnualEnergy_AcrossLayouts = ...
                std( ...
                currentLayouts.MeanAnnualEnergy, ...
                'omitnan');

        end


        overallLayoutSummary = ...
            [overallLayoutSummary; newRow];

    end

end


overallLayoutSummary = ...
    sortrows( ...
    overallLayoutSummary, ...
    { ...
    'ScenarioOrder', ...
    'TrainingSampleSize' ...
    });


%% ============================================================
%% 11. 輸出 Excel + MAT
%% ============================================================

outputExcelFile = ...
    fullfile( ...
    outputFolder, ...
    'validation_randomStage2_N35.xlsx');


outputMatFile = ...
    fullfile( ...
    outputFolder, ...
    'validation_randomStage2_N35.mat');


if isfile(outputExcelFile)
    delete(outputExcelFile);
end


%% ------------------------------------------------------------
%% 每一筆原始 validation
%% ------------------------------------------------------------

writetable( ...
    allValidationResults, ...
    outputExcelFile, ...
    'Sheet', ...
    'AllValidationResults');


%% ------------------------------------------------------------
%% 每個 layout：100 wind seeds mean
%% ------------------------------------------------------------

writetable( ...
    layoutMeanSummary, ...
    outputExcelFile, ...
    'Sheet', ...
    'LayoutMeanSummary');


%% ------------------------------------------------------------
%% 10 layouts overall mean
%% ------------------------------------------------------------

writetable( ...
    overallLayoutSummary, ...
    outputExcelFile, ...
    'Sheet', ...
    'OverallLayoutSummary');


%% ------------------------------------------------------------
%% Scenario info
%% ------------------------------------------------------------

writetable( ...
    scenarioInfo, ...
    outputExcelFile, ...
    'Sheet', ...
    'ScenarioInfo');


%% ------------------------------------------------------------
%% MAT: 所有資料完整保留
%% ------------------------------------------------------------

save( ...
    outputMatFile, ...
    'allValidationResults', ...
    'layoutMeanSummary', ...
    'overallLayoutSummary', ...
    'scenarioInfo', ...
    'periodData', ...
    'validationScenarios', ...
    'sampleList', ...
    'windSeedList', ...
    'layoutSeedList', ...
    'nTurbine', ...
    'operatingPeriodsPerYear', ...
    '-v7.3');


%% ============================================================
%% 12. 每個 layout 各畫一張圖
%%
%% 每張圖：
%% x = training sample size
%% y = 100 wind seeds 的 mean validation CEEP
%%
%% 每個 validation period × 每個 layout 一張
%%
%% 3 periods × 10 layouts = 30 figures
%% ============================================================

plotInfo = table();


for s = 1:nScenario

    scenario = ...
        validationScenarios(s);


    for l = 1:numel(layoutSeedList)

        layoutSeed = ...
            layoutSeedList(l);


        idx = ...
            layoutMeanSummary.ScenarioID == scenario.ID & ...
            layoutMeanSummary.LayoutSeed == layoutSeed;


        plotData = ...
            layoutMeanSummary(idx, :);


        plotData = ...
            sortrows( ...
            plotData, ...
            'TrainingSampleSize');


        x = ...
            plotData.TrainingSampleSize;


        y = ...
            plotData.MeanCEEP ...
            * ceepPlotScale;


        fig = ...
            figure('Visible', 'off');


        plot( ...
            x, ...
            y, ...
            '-o', ...
            'LineWidth', 1.5, ...
            'MarkerSize', 6);


        grid on;
        box on;


        xlabel( ...
            'Training sample size');


        ylabel( ...
            sprintf( ...
            'Mean validation CEEP \\times 10^{%d}', ...
            round(log10(ceepPlotScale))));


        title( ...
            sprintf( ...
            ['Random Stage 2, Layout seed %d, %s\n' ...
             'Mean across %d wind seeds'], ...
             layoutSeed, ...
             scenario.DisplayName, ...
             numel(windSeedList)));


        plotFile = ...
            fullfile( ...
            outputFolder, ...
            sprintf( ...
            ['layoutSeed%d_CEEP_%s_' ...
             'mean_%dWindSeeds.png'], ...
             layoutSeed, ...
             char(scenario.ID), ...
             numel(windSeedList)));


        saveas( ...
            fig, ...
            plotFile);


        close(fig);


        newPlotRow = table();

        newPlotRow.PlotType = ...
            "IndividualLayout";

        newPlotRow.ScenarioID = ...
            scenario.ID;

        newPlotRow.ValidationPeriod = ...
            scenario.DisplayName;

        newPlotRow.LayoutSeed = ...
            layoutSeed;

        newPlotRow.PlotFile = ...
            string(plotFile);


        plotInfo = ...
            [plotInfo; newPlotRow];

    end

end


%% ============================================================
%% 13. 10 個 layouts 的 overall mean 圖
%%
%% 每個 validation period 一張
%% 共 3 張
%% ============================================================

for s = 1:nScenario

    scenario = ...
        validationScenarios(s);


    idx = ...
        overallLayoutSummary.ScenarioID == ...
        scenario.ID;


    plotData = ...
        overallLayoutSummary(idx, :);


    plotData = ...
        sortrows( ...
        plotData, ...
        'TrainingSampleSize');


    x = ...
        plotData.TrainingSampleSize;


    y = ...
        plotData.MeanCEEP_AcrossLayouts ...
        * ceepPlotScale;


    fig = ...
        figure('Visible', 'off');


    plot( ...
        x, ...
        y, ...
        '-o', ...
        'LineWidth', 1.5, ...
        'MarkerSize', 7);


    grid on;
    box on;


    xlabel( ...
        'Training sample size');


    ylabel( ...
        sprintf( ...
        'Mean validation CEEP \\times 10^{%d}', ...
        round(log10(ceepPlotScale))));


    title( ...
        sprintf( ...
        ['Random Stage 2, %s\n' ...
         'Mean across %d layouts × %d wind seeds'], ...
         scenario.DisplayName, ...
         numel(layoutSeedList), ...
         numel(windSeedList)));


    plotFile = ...
        fullfile( ...
        outputFolder, ...
        sprintf( ...
        ['overall_CEEP_%s_' ...
         'mean_%dLayouts_%dWindSeeds.png'], ...
         char(scenario.ID), ...
         numel(layoutSeedList), ...
         numel(windSeedList)));


    saveas( ...
        fig, ...
        plotFile);


    close(fig);


    newPlotRow = table();

    newPlotRow.PlotType = ...
        "OverallLayouts";

    newPlotRow.ScenarioID = ...
        scenario.ID;

    newPlotRow.ValidationPeriod = ...
        scenario.DisplayName;

    newPlotRow.LayoutSeed = ...
        NaN;

    newPlotRow.PlotFile = ...
        string(plotFile);


    plotInfo = ...
        [plotInfo; newPlotRow];

end


%% ------------------------------------------------------------
%% Save plot list
%% ------------------------------------------------------------

writetable( ...
    plotInfo, ...
    outputExcelFile, ...
    'Sheet', ...
    'PlotFiles');


%% ============================================================
%% 14. 完成
%% ============================================================

successfulCount = ...
    sum( ...
    allValidationResults.Status == "success");


failedCount = ...
    sum( ...
    allValidationResults.Status == "failed");


missingCount = ...
    sum( ...
    allValidationResults.Status == "missing");


fprintf('\n');
fprintf('============================================================\n');
fprintf('Random Stage 2 validation completed\n');
fprintf('============================================================\n');

fprintf('All validation rows      : %d\n', ...
    height(allValidationResults));

fprintf('Successful evaluations   : %d\n', ...
    successfulCount);

fprintf('Failed evaluations       : %d\n', ...
    failedCount);

fprintf('Missing optimization rows: %d\n', ...
    missingCount);

fprintf('\n');

fprintf('Layout mean rows         : %d\n', ...
    height(layoutMeanSummary));

fprintf('Overall summary rows     : %d\n', ...
    height(overallLayoutSummary));

fprintf('\n');

fprintf('Excel:\n%s\n', ...
    outputExcelFile);

fprintf('\n');

fprintf('MAT:\n%s\n', ...
    outputMatFile);

fprintf('\n');

fprintf('Output folder:\n%s\n', ...
    outputFolder);

fprintf('============================================================\n');


%% ============================================================
%% Local functions
%% ============================================================


function [wd, ws] = readOneWindPeriod( ...
    directionFile, ...
    speedFile, ...
    periodDisplayName)

% 讀取單一年度風向與風速。


    fprintf('\n');
    fprintf('------------------------------------------------------------\n');
    fprintf('讀取期間：%s\n', ...
        periodDisplayName);


    if ~isfile(directionFile)

        error( ...
            '找不到 wind direction file：\n%s', ...
            directionFile);

    end


    if ~isfile(speedFile)

        error( ...
            '找不到 wind speed file：\n%s', ...
            speedFile);

    end


    wd = ...
        readmatrix(directionFile);

    ws = ...
        readmatrix(speedFile);


    if isempty(wd)

        error( ...
            '%s wind direction 沒有資料。', ...
            periodDisplayName);

    end


    if isempty(ws)

        error( ...
            '%s wind speed 沒有資料。', ...
            periodDisplayName);

    end


    wd = ...
        wd(:)';

    ws = ...
        ws(:)';


    if numel(wd) ~= numel(ws)

        error( ...
            ['%s wd/ws 筆數不同：' ...
             'wd=%d, ws=%d'], ...
             periodDisplayName, ...
             numel(wd), ...
             numel(ws));

    end


    validIndex = ...
        isfinite(wd) ...
        & isfinite(ws);


    invalidCount = ...
        sum(~validIndex);


    if invalidCount > 0

        warning( ...
            '%s 移除 %d 筆 NaN / Inf。', ...
            periodDisplayName, ...
            invalidCount);

    end


    wd = ...
        wd(validIndex);

    ws = ...
        ws(validIndex);


    if any(ws < 0)

        error( ...
            '%s 出現負風速。', ...
            periodDisplayName);

    end


    wd = ...
        mod(wd, 360);


    fprintf( ...
        '有效資料筆數：%d\n', ...
        numel(ws));

end



function row = makeValidationRow( ...
    scenario, ...
    trainingSampleSize, ...
    windSeed, ...
    layoutSeed, ...
    expectedNTurbine, ...
    trainingDetails, ...
    validationDetails, ...
    validationCEEP, ...
    validationTimeSeconds, ...
    resultFile, ...
    status, ...
    errorMessage)

% 建立每一筆 validation result。


    row = table();


    %% Validation information

    row.ScenarioOrder = ...
        scenario.Order;

    row.ScenarioID = ...
        string(scenario.ID);

    row.ValidationPeriod = ...
        string(scenario.DisplayName);

    row.ValidationYears = ...
        scenario.NumberOfYears;

    row.ValidationSampleSize = ...
        scenario.NumberOfSamples;


    %% Training identification

    row.TrainingSampleSize = ...
        trainingSampleSize;

    row.WindSeed = ...
        windSeed;

    row.LayoutSeed = ...
        layoutSeed;

    row.ExpectedNumberOfTurbines = ...
        expectedNTurbine;


    %% Training Stage 2 results

    row.TrainingNumberOfTurbines = ...
        getDetailValue( ...
        trainingDetails, ...
        'nTurbine');

    row.TrainingCEEP = ...
        getDetailValue( ...
        trainingDetails, ...
        'CEEP');

    row.TrainingAnnualEnergy = ...
        getDetailValue( ...
        trainingDetails, ...
        'annualEnergy');

    row.TrainingCost = ...
        getDetailValue( ...
        trainingDetails, ...
        'cost');


    %% Validation

    row.ValidationNumberOfTurbines = ...
        getDetailValue( ...
        validationDetails, ...
        'nTurbine');

    row.ValidationCEEP = ...
        validationCEEP;

    row.ValidationAnnualEnergy = ...
        getDetailValue( ...
        validationDetails, ...
        'annualEnergy');

    row.ValidationCost = ...
        getDetailValue( ...
        validationDetails, ...
        'cost');


    %% Time

    row.ValidationTimeSeconds = ...
        validationTimeSeconds;

    row.ValidationTimeMinutes = ...
        validationTimeSeconds / 60;


    %% Status

    row.Status = ...
        string(status);

    row.ErrorMessage = ...
        string(errorMessage);

    row.ResultFile = ...
        string(resultFile);

end



function value = getDetailValue( ...
    details, ...
    fieldName)

% 安全讀取 details field。


    if isempty(details) ...
            || ~isstruct(details) ...
            || ~isfield(details, fieldName)

        value = NaN;

    else

        value = ...
            details.(fieldName);

    end

end