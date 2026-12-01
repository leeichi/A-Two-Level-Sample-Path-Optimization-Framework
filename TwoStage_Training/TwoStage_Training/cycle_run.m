%% cycle_run.m
% 對多個風況樣本數與多個 seed 批次執行最佳化

clear; clc; close all;

%% 1. 設定要跑的樣本數與 seed

% sampleList = [10,20,30,40,50,60,70,80,90,100,110,120,130,140,150];
sampleList = [10];
% seedList = 1:5;
seedList = 1:100;
% seedList = 1;
%% 2. 建立輸出資料夾

resultFolder = 'batch_results';

if ~exist(resultFolder, 'dir')
    mkdir(resultFolder);
end

%% 3. 初始化 summary table

summaryTable = table();

%% 4. 批次執行

for s = 1:length(sampleList)

    nWindSample = sampleList(s);

    for r = 1:length(seedList)

        seedIndex = seedList(r);

        fprintf('\n\n');
        fprintf('============================================================\n');
        fprintf('開始執行 nWindSample = %d, seed = %d\n', nWindSample, seedIndex);
        fprintf('============================================================\n');

        try

            %% 4.1 跑單一樣本數與 seed 的最佳化

            results = runOneWindSample(nWindSample, seedIndex);

            %% 4.2 儲存單一結果

            resultFile = fullfile(resultFolder, ...
                sprintf('result_nWindSample_%d_seed%d.mat', ...
                nWindSample, seedIndex));

            save(resultFile, 'results');

            %% 4.3 儲存 layout 圖

            level1FigureFile = fullfile(resultFolder, ...
                sprintf('layout_level1_nWindSample_%d_seed%d.png', ...
                nWindSample, seedIndex));

            figure('Visible', 'off');
            plotWindFarmLayout(results.xBestCoordinates, results.terrain);
            title(sprintf('Level 1 Layout, nWindSample = %d, seed = %d', ...
                nWindSample, seedIndex));
            saveas(gcf, level1FigureFile);
            close(gcf);

            level2FigureFile = fullfile(resultFolder, ...
                sprintf('layout_level2_nWindSample_%d_seed%d.png', ...
                nWindSample, seedIndex));

            figure('Visible', 'off');
            plotWindFarmLayout(results.xBestContinuous, results.terrain);
            title(sprintf('Level 2 Layout, nWindSample = %d, seed = %d', ...
                nWindSample, seedIndex));
            saveas(gcf, level2FigureFile);
            close(gcf);

            %% 4.4 加入 summary table

            newRow = table();

            newRow.nWindSample = nWindSample;
            newRow.seedIndex = seedIndex;

            newRow.Level1_NumberOfTurbines = results.detailsLevel1.nTurbine;
            newRow.Level1_CEEP = results.detailsLevel1.CEEP;
            newRow.Level1_AnnualEnergy = results.detailsLevel1.annualEnergy;
            newRow.Level1_Cost = results.detailsLevel1.cost;

            newRow.Level2_NumberOfTurbines = results.detailsLevel2.nTurbine;
            newRow.Level2_CEEP = results.detailsLevel2.CEEP;
            newRow.Level2_AnnualEnergy = results.detailsLevel2.annualEnergy;
            newRow.Level2_Cost = results.detailsLevel2.cost;
            
            newRow.TotalTimeSeconds = results.timing.totalTimeSeconds;
            newRow.TotalTimeMinutes = results.timing.totalTimeMinutes;
            
            newRow.PhaseI_TimeSeconds = results.timing.phaseITimeSeconds;
            newRow.PhaseI_TimeMinutes = results.timing.phaseITimeSeconds / 60;
            
            newRow.PhaseII_TimeSeconds = results.timing.phaseIITimeSeconds;
            newRow.PhaseII_TimeMinutes = results.timing.phaseIITimeSeconds / 60;
            
            newRow.Stage2_TimeSeconds = results.timing.stage2TimeSeconds;
            newRow.Stage2_TimeMinutes = results.timing.stage2TimeMinutes;

            if isfield(results.timing, 'wakePrecomputeTimeSeconds')
                newRow.WakePrecompute_TimeSeconds = results.timing.wakePrecomputeTimeSeconds;
                newRow.WakePrecompute_TimeMinutes = results.timing.wakePrecomputeTimeMinutes;
            else
                newRow.WakePrecompute_TimeSeconds = NaN;
                newRow.WakePrecompute_TimeMinutes = NaN;
            end

            if isfield(results, 'layoutCacheStats')
                newRow.LayoutCache_Requests = results.layoutCacheStats.nRequests;
                newRow.LayoutCache_Hits = results.layoutCacheStats.nHits;
                newRow.LayoutCache_Misses = results.layoutCacheStats.nMisses;
                newRow.LayoutCache_StoredLayouts = results.layoutCacheStats.nStoredLayouts;
                newRow.LayoutCache_HitRate = results.layoutCacheStats.hitRate;
            else
                newRow.LayoutCache_Requests = NaN;
                newRow.LayoutCache_Hits = NaN;
                newRow.LayoutCache_Misses = NaN;
                newRow.LayoutCache_StoredLayouts = NaN;
                newRow.LayoutCache_HitRate = NaN;
            end

            newRow.ResultFile = string(resultFile);
            newRow.Level1FigureFile = string(level1FigureFile);
            newRow.Level2FigureFile = string(level2FigureFile);

            newRow.Status = "success";
            newRow.ErrorMessage = "";

            summaryTable = [summaryTable; newRow];

            fprintf('完成 nWindSample = %d, seed = %d\n', ...
                nWindSample, seedIndex);

        catch ME

            %% 4.5 如果某一組失敗，也不要讓整個 batch 中斷

            warning('nWindSample = %d, seed = %d 執行失敗：%s', ...
                nWindSample, seedIndex, ME.message);

            newRow = table();

            newRow.nWindSample = nWindSample;
            newRow.seedIndex = seedIndex;

            newRow.Level1_NumberOfTurbines = NaN;
            newRow.Level1_CEEP = NaN;
            newRow.Level1_AnnualEnergy = NaN;
            newRow.Level1_Cost = NaN;

            newRow.Level2_NumberOfTurbines = NaN;
            newRow.Level2_CEEP = NaN;
            newRow.Level2_AnnualEnergy = NaN;
            newRow.Level2_Cost = NaN;
            
            newRow.TotalTimeSeconds = NaN;
            newRow.TotalTimeMinutes = NaN;
            
            newRow.PhaseI_TimeSeconds = NaN;
            newRow.PhaseI_TimeMinutes = NaN;
            
            newRow.PhaseII_TimeSeconds = NaN;
            newRow.PhaseII_TimeMinutes = NaN;
            
            newRow.Stage2_TimeSeconds = NaN;
            newRow.Stage2_TimeMinutes = NaN;

            newRow.WakePrecompute_TimeSeconds = NaN;
            newRow.WakePrecompute_TimeMinutes = NaN;
            newRow.LayoutCache_Requests = NaN;
            newRow.LayoutCache_Hits = NaN;
            newRow.LayoutCache_Misses = NaN;
            newRow.LayoutCache_StoredLayouts = NaN;
            newRow.LayoutCache_HitRate = NaN;
            

            newRow.ResultFile = "";
            newRow.Level1FigureFile = "";
            newRow.Level2FigureFile = "";

            newRow.Status = "failed";
            newRow.ErrorMessage = string(ME.message);

            summaryTable = [summaryTable; newRow];

        end

        %% 4.6 每跑完一組就更新 summary，避免中途當掉資料遺失

        summaryMatFile = fullfile(resultFolder, 'batch_summary.mat');
        summaryExcelFile = fullfile(resultFolder, 'batch_summary.xlsx');

        save(summaryMatFile, 'summaryTable');
        writetable(summaryTable, summaryExcelFile);

        fprintf('已更新 summary：%s\n', summaryExcelFile);

    end

end

fprintf('\n============================================================\n');
fprintf('全部批次執行完成。\n');
fprintf('結果資料夾：%s\n', resultFolder);
fprintf('============================================================\n');