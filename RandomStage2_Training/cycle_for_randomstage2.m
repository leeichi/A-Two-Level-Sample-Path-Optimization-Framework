%% cycle_for_randomstage2.m
%
% Random initial layout + Stage 2 only
%
% Experimental design:
%
% For each nWindSample:
%
%   wind seed = 1:100
%       layout seed = 1:100
%
% Therefore:
%
%   100 wind seeds x 100 random layouts
%   = 10,000 Stage 2 runs per nWindSample
%
% Fixed number of turbines = 35
%
% Random layouts are stored in:
%
%   random_layouts_N35/
%       random_layout_N35_seed1.mat
%       ...
%       random_layout_N35_seed100.mat

clear;
clc;
close all;


%% ============================================================
%% 1. Experimental settings
%% ============================================================

% ------------------------------------------------------------
% Training sample sizes
% ------------------------------------------------------------

% 目前先跑 m = 10
% sampleList = [10];

% 之後如果要跑：
% sampleList = [50, 100, 150];
% sampleList = [70,80,120,130];
sampleList = [130];

% ------------------------------------------------------------
% Wind-data seeds
% ------------------------------------------------------------

windSeedList = 50:100;


% ------------------------------------------------------------
% Random-layout seeds
% ------------------------------------------------------------

layoutSeedList = 1:10;


% ------------------------------------------------------------
% Fixed number of turbines
% ------------------------------------------------------------

nRandomTurbine = 35;


%% ============================================================
%% 2. Figure saving setting
%% ============================================================

% 100 x 100 = 10,000 runs
% 如果每次都存 Initial + Final 圖，
% 單一 m 就會產生 20,000 張圖片。
%
% 建議正式大量實驗先 false。
% 若測試時想看 layout，可以改 true。

saveFigures = false;


%% ============================================================
%% 3. Result folder
%% ============================================================

resultFolder = sprintf( ...
    'batch_results_randomStage2_N%d', ...
    nRandomTurbine);

if ~exist(resultFolder, 'dir')
    mkdir(resultFolder);
end


%% ============================================================
%% 4. Initialize summary table
%% ============================================================

summaryTable = table();


%% ============================================================
%% 5. Count total number of runs
%% ============================================================

totalRuns = ...
    length(sampleList) ...
    * length(windSeedList) ...
    * length(layoutSeedList);

currentRun = 0;

fprintf('\n');
fprintf('============================================================\n');
fprintf('Random Stage 2 experiment\n');
fprintf('============================================================\n');
fprintf('Number of turbines     : %d\n', nRandomTurbine);
fprintf('Number of m values     : %d\n', length(sampleList));
fprintf('Wind seeds             : %d\n', length(windSeedList));
fprintf('Random layout seeds    : %d\n', length(layoutSeedList));
fprintf('Total Stage 2 runs     : %d\n', totalRuns);
fprintf('============================================================\n');


%% ============================================================
%% 6. Main loops
%% ============================================================

for s = 1:length(sampleList)

    nWindSample = sampleList(s);


    for w = 1:length(windSeedList)

        windSeed = windSeedList(w);


        for l = 1:length(layoutSeedList)

            layoutSeed = layoutSeedList(l);

            currentRun = currentRun + 1;


            fprintf('\n\n');
            fprintf('============================================================\n');
            fprintf('Run %d / %d\n', currentRun, totalRuns);
            fprintf('m = %d\n', nWindSample);
            fprintf('wind seed = %d\n', windSeed);
            fprintf('layout seed = %d\n', layoutSeed);
            fprintf('N = %d\n', nRandomTurbine);
            fprintf('============================================================\n');


            try

                %% ====================================================
                %% 6.1 Run Stage 2
                %% ====================================================

                results = runOneWindSample_RandomStage2( ...
                    nWindSample, ...
                    windSeed, ...
                    layoutSeed, ...
                    nRandomTurbine);


                %% ====================================================
                %% 6.2 Save result MAT file
                %% ====================================================

                resultFile = fullfile( ...
                    resultFolder, ...
                    sprintf( ...
                    'result_N%d_m%d_windSeed%d_layoutSeed%d.mat', ...
                    nRandomTurbine, ...
                    nWindSample, ...
                    windSeed, ...
                    layoutSeed));


                save(resultFile, ...
                    'results');


                %% ====================================================
                %% 6.3 Optional: save layout figures
                %% ====================================================

                initialFigureFile = "";
                stage2FigureFile = "";


                if saveFigures

                    % ----------------------------------------
                    % Initial random layout
                    % ----------------------------------------

                    initialFigureFile = fullfile( ...
                        resultFolder, ...
                        sprintf( ...
                        'layout_initial_N%d_m%d_windSeed%d_layoutSeed%d.png', ...
                        nRandomTurbine, ...
                        nWindSample, ...
                        windSeed, ...
                        layoutSeed));


                    figure('Visible', 'off');

                    plotWindFarmLayout( ...
                        results.initialCoordinates, ...
                        results.terrain);

                    title(sprintf( ...
                        'Initial Random Layout, N=%d, m=%d, windSeed=%d, layoutSeed=%d', ...
                        nRandomTurbine, ...
                        nWindSample, ...
                        windSeed, ...
                        layoutSeed));

                    saveas(gcf, ...
                        char(initialFigureFile));

                    close(gcf);


                    % ----------------------------------------
                    % Stage 2 final layout
                    % ----------------------------------------

                    stage2FigureFile = fullfile( ...
                        resultFolder, ...
                        sprintf( ...
                        'layout_stage2_N%d_m%d_windSeed%d_layoutSeed%d.png', ...
                        nRandomTurbine, ...
                        nWindSample, ...
                        windSeed, ...
                        layoutSeed));


                    figure('Visible', 'off');

                    plotWindFarmLayout( ...
                        results.xBestContinuous, ...
                        results.terrain);

                    title(sprintf( ...
                        'Stage 2 Layout, N=%d, m=%d, windSeed=%d, layoutSeed=%d', ...
                        nRandomTurbine, ...
                        nWindSample, ...
                        windSeed, ...
                        layoutSeed));

                    saveas(gcf, ...
                        char(stage2FigureFile));

                    close(gcf);

                end


                %% ====================================================
                %% 6.4 Create summary row
                %% ====================================================

                newRow = table();


                % ----------------------------------------------------
                % Identification
                % ----------------------------------------------------

                newRow.Method = ...
                    "RandomStage2Only";

                newRow.nWindSample = ...
                    nWindSample;

                newRow.WindSeed = ...
                    windSeed;

                newRow.LayoutSeed = ...
                    layoutSeed;

                newRow.NumberOfTurbines = ...
                    nRandomTurbine;


                % ----------------------------------------------------
                % Initial random layout
                % ----------------------------------------------------

                newRow.Initial_CEEP = ...
                    results.detailsInitial.CEEP;

                newRow.Initial_AnnualEnergy = ...
                    results.detailsInitial.annualEnergy;

                newRow.Initial_Cost = ...
                    results.detailsInitial.cost;

                newRow.Initial_MinDistance = ...
                    results.initialMinimumDistance;


                % ----------------------------------------------------
                % Stage 2
                % ----------------------------------------------------

                newRow.Stage2_CEEP = ...
                    results.detailsLevel2.CEEP;

                newRow.Stage2_AnnualEnergy = ...
                    results.detailsLevel2.annualEnergy;

                newRow.Stage2_Cost = ...
                    results.detailsLevel2.cost;

                newRow.Stage2_MinDistance = ...
                    results.finalMinimumDistance;


                % ----------------------------------------------------
                % Improvement
                % ----------------------------------------------------

                newRow.CEEP_Improvement = ...
                    results.CEEPImprovement;

                newRow.CEEP_ImprovementPercent = ...
                    results.CEEPImprovementPercent;


                % ----------------------------------------------------
                % Timing
                % ----------------------------------------------------

                newRow.TotalTimeSeconds = ...
                    results.timing.totalTimeSeconds;

                newRow.TotalTimeMinutes = ...
                    results.timing.totalTimeMinutes;

                newRow.Stage2_TimeSeconds = ...
                    results.timing.stage2TimeSeconds;

                newRow.Stage2_TimeMinutes = ...
                    results.timing.stage2TimeMinutes;


                % ----------------------------------------------------
                % Patternsearch information
                % ----------------------------------------------------

                newRow.Stage2_ExitFlag = ...
                    results.output.exitFlag;


                % ----------------------------------------------------
                % Files
                % ----------------------------------------------------

                newRow.RandomLayoutFile = ...
                    string(results.randomLayoutFile);

                newRow.ResultFile = ...
                    string(resultFile);

                newRow.InitialFigureFile = ...
                    string(initialFigureFile);

                newRow.Stage2FigureFile = ...
                    string(stage2FigureFile);


                % ----------------------------------------------------
                % Status
                % ----------------------------------------------------

                newRow.Status = ...
                    "success";

                newRow.ErrorMessage = ...
                    "";


                %% Add row

                summaryTable = ...
                    [summaryTable; newRow];


                fprintf('\n');
                fprintf('SUCCESS: m=%d, windSeed=%d, layoutSeed=%d\n', ...
                    nWindSample, ...
                    windSeed, ...
                    layoutSeed);


            catch ME

                %% ====================================================
                %% 6.5 Failure
                %% ====================================================

                warning( ...
                    ['m=%d, windSeed=%d, layoutSeed=%d failed: %s'], ...
                    nWindSample, ...
                    windSeed, ...
                    layoutSeed, ...
                    ME.message);


                newRow = table();


                newRow.Method = ...
                    "RandomStage2Only";

                newRow.nWindSample = ...
                    nWindSample;

                newRow.WindSeed = ...
                    windSeed;

                newRow.LayoutSeed = ...
                    layoutSeed;

                newRow.NumberOfTurbines = ...
                    nRandomTurbine;


                newRow.Initial_CEEP = NaN;
                newRow.Initial_AnnualEnergy = NaN;
                newRow.Initial_Cost = NaN;
                newRow.Initial_MinDistance = NaN;


                newRow.Stage2_CEEP = NaN;
                newRow.Stage2_AnnualEnergy = NaN;
                newRow.Stage2_Cost = NaN;
                newRow.Stage2_MinDistance = NaN;


                newRow.CEEP_Improvement = NaN;
                newRow.CEEP_ImprovementPercent = NaN;


                newRow.TotalTimeSeconds = NaN;
                newRow.TotalTimeMinutes = NaN;

                newRow.Stage2_TimeSeconds = NaN;
                newRow.Stage2_TimeMinutes = NaN;


                newRow.Stage2_ExitFlag = NaN;


                newRow.RandomLayoutFile = "";

                newRow.ResultFile = "";

                newRow.InitialFigureFile = "";

                newRow.Stage2FigureFile = "";


                newRow.Status = ...
                    "failed";

                newRow.ErrorMessage = ...
                    string(ME.message);


                summaryTable = ...
                    [summaryTable; newRow];

            end


            %% ========================================================
            %% 6.6 Update summary after EVERY run
            %% ========================================================

            summaryMatFile = fullfile( ...
                resultFolder, ...
                'batch_summary_randomStage2.mat');


            summaryExcelFile = fullfile( ...
                resultFolder, ...
                'batch_summary_randomStage2.xlsx');


            save( ...
                summaryMatFile, ...
                'summaryTable');


            writetable( ...
                summaryTable, ...
                summaryExcelFile);


            fprintf( ...
                'Summary updated: %d / %d\n', ...
                currentRun, ...
                totalRuns);

        end

    end

end


%% ============================================================
%% 7. Finished
%% ============================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf('Random Stage 2 experiment completed\n');
fprintf('============================================================\n');
fprintf('N = %d\n', nRandomTurbine);
fprintf('Total runs = %d\n', totalRuns);
fprintf('Result folder:\n');
fprintf('%s\n', resultFolder);
fprintf('============================================================\n');