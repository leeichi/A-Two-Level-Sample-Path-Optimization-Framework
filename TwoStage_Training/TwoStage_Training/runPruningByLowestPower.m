function [xBest, history] = runPruningByLowestPower(x0, wd, ws, terrain, params)
% runPruningHeuristic 執行離散風機移除 heuristic
%
% 輸入：
%   x0       初始 binary layout，1 表示放風機，0 表示不放
%   wd       風向資料
%   ws       風速資料
%   terrain  地形資料，包含候選點座標
%   params   參數設定
%
% 輸出：
%   xBest    heuristic 過程中找到的最佳 binary layout
%   history  儲存每一輪的目標函式值、移除順序與最佳結果

    %% 1. 初始化

    nCandidate = params.nCandidate;

    xCurrent = x0;

    objectiveHistory = zeros(1, nCandidate);
    nTurbineHistory = zeros(1, nCandidate);
    meanPowerHistory = zeros(1, nCandidate);
    minPowerHistory = zeros(1, nCandidate);
    removeList = zeros(1, nCandidate);

    %% 2. 逐步移除風機

    for iter = 1:nCandidate

        % 計算目前 layout 的目標函式值，以及每台風機的累積發電量
        [objectiveValue, windPowers, details] = evaluateWindFarmBinary(xCurrent, wd, ws, terrain, params);

        % 儲存本輪資訊
        objectiveHistory(iter) = objectiveValue;
        nTurbineHistory(iter) = sum(xCurrent);

        % 找出目前還存在的風機
        activeIndex = find(xCurrent == 1);
        activePowers = windPowers(activeIndex);

        % 計算目前仍存在風機的平均發電量
        meanPowerHistory(iter) = mean(activePowers);

        % 如果只剩一台風機，就不用再移除了
        if sum(xCurrent) <= 1
            minPowerHistory(iter) = activePowers(1);

            fprintf('第 %d 輪：風機數量 = %d，OF = %.12f，平均發電量 = %.12f，最低發電量 = %.12f，停止移除\n', ...
                iter, sum(xCurrent), objectiveValue, meanPowerHistory(iter), minPowerHistory(iter));

            break;
        end

        % 找出目前還存在的風機中，累積發電量最低者
        [minimumPower, localMinIndex] = min(activePowers);

        idxRemove = activeIndex(localMinIndex);

        minPowerHistory(iter) = minimumPower;
        removeList(iter) = idxRemove;

        % 印出本輪資訊
        fprintf('第 %d 輪：風機數量 = %d，OF = %.12f，平均發電量 = %.12f，最低發電量 = %.12f，移除候選點 %d\n', ...
            iter, sum(xCurrent), objectiveValue, meanPowerHistory(iter), minimumPower, idxRemove);

        % 移除該風機
        xCurrent(idxRemove) = 0;

    end

    %% 3. 移除沒有使用到的 history 空位

    validIter = objectiveHistory ~= 0;

    objectiveHistory = objectiveHistory(validIter);
    nTurbineHistory = nTurbineHistory(validIter);
    meanPowerHistory = meanPowerHistory(validIter);
    minPowerHistory = minPowerHistory(validIter);
    removeList = removeList(removeList ~= 0);

    %% 4. 找出 heuristic 過程中目標函式值最小的一輪

    [bestObjective, bestIter] = min(objectiveHistory);

    % 第 bestIter 輪的 objective 是在移除第 bestIter 台之前算的
    % 所以最佳 layout 應該移除前 bestIter - 1 台風機
    xBest = ones(1, nCandidate);

    if bestIter > 1
        removedBeforeBest = removeList(1:bestIter-1);
        xBest(removedBeforeBest) = 0;
    end

    %% 5. 整理輸出紀錄

    history.objectiveHistory = objectiveHistory;
    history.nTurbineHistory = nTurbineHistory;
    history.meanPowerHistory = meanPowerHistory;
    history.minPowerHistory = minPowerHistory;
    history.removeList = removeList;

    history.bestObjective = bestObjective;
    history.bestIter = bestIter;
    history.nTurbinesBest = sum(xBest);

end