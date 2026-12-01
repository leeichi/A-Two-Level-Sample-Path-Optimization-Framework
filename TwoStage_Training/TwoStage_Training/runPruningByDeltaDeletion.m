function [xBest, history] = runPruningByDeltaDeletion(x0, wd, ws, terrain, params)
% runPruningByDeltaDeletion
% Algorithm 1 Phase I：使用 marginal deletion score Delta_m
%
% Delta_m(b) = CEEP_m(z_Delta(b^{-m})) - CEEP_m(z_Delta(b))
%
% 若 min Delta_m < 0，刪除該風機；否則停止。

    nCandidate = params.nCandidate;
    xCurrent = x0;

    if isfield(params, 'phaseITolerance')
        tolerance = params.phaseITolerance;
    else
        tolerance = 0;
    end

    objectiveHistory = [];
    nTurbineHistory = [];
    annualEnergyHistory = [];
    meanScenarioEnergyHistory = [];
    costHistory = [];
    removedIndexHistory = [];
    deltaHistory = [];
    
    %計算初始CEEP
    [currentObjective, ~, currentDetails] = evaluateWindFarmBinary(xCurrent, wd, ws, terrain, params);

    fprintf('\n========== Phase I: Delta_m Deletion ==========\n');

    for iter = 1:nCandidate

        activeIndex = find(xCurrent == 1);
        nTurbine = length(activeIndex);

        objectiveHistory(end + 1) = currentObjective;
        nTurbineHistory(end + 1) = nTurbine;
        annualEnergyHistory(end + 1) = currentDetails.annualEnergy;
        meanScenarioEnergyHistory(end + 1) = currentDetails.meanScenarioEnergy;
        costHistory(end + 1) = currentDetails.cost;

        if nTurbine <= 1
            fprintf('第 %d 輪：風機數量 = %d，CEEP = %.12e，停止移除\n',iter, nTurbine, currentObjective);
            break;
        end

        deltaList = inf(1, nTurbine);
        trialObjectiveList = inf(1, nTurbine);

        for localIndex = 1:nTurbine

            idxRemove = activeIndex(localIndex);

            xTrial = xCurrent;
            xTrial(idxRemove) = 0;

            [trialObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wd, ws, terrain, params);

            trialObjectiveList(localIndex) = trialObjective;
            deltaList(localIndex) = trialObjective - currentObjective;

        end

        [minimumDelta, bestLocalIndex] = min(deltaList);
        idxRemoveBest = activeIndex(bestLocalIndex);
        bestTrialObjective = trialObjectiveList(bestLocalIndex);

        if minimumDelta < -tolerance

            fprintf('第 %d 輪：風機數量 = %d，CEEP = %.12e，min Delta = %.12e，移除候選點 %d\n',iter, nTurbine, currentObjective, minimumDelta, idxRemoveBest);

            xCurrent(idxRemoveBest) = 0;
            currentObjective = bestTrialObjective;

            [~, ~, currentDetails] = evaluateWindFarmBinary(xCurrent, wd, ws, terrain, params);

            removedIndexHistory(end + 1) = idxRemoveBest;
            deltaHistory(end + 1) = minimumDelta;

        else

            fprintf('第 %d 輪：風機數量 = %d，CEEP = %.12e，min Delta = %.12e，沒有移除可改善，停止 Phase I\n', iter, nTurbine, currentObjective, minimumDelta);
            break;

        end

    end

    xBest = xCurrent;
    bestObjective = currentObjective;

    [~, ~, finalDetails] = evaluateWindFarmBinary( ...
        xBest, wd, ws, terrain, params);

    fprintf('Phase I 完成：風機數量 = %d，CEEP = %.12e\n',sum(xBest), bestObjective);
    fprintf('================================================\n\n');

    history.objectiveHistory = objectiveHistory;
    history.nTurbineHistory = nTurbineHistory;
    history.annualEnergyHistory = annualEnergyHistory;
    history.meanScenarioEnergyHistory = meanScenarioEnergyHistory;
    history.costHistory = costHistory;
    history.removedIndexHistory = removedIndexHistory;
    history.deltaHistory = deltaHistory;
    history.phaseIObjective = bestObjective;
    history.phaseINTurbines = sum(xBest);
    history.phaseIFinalDetails = finalDetails;


    history.bestObjective = bestObjective;
    history.bestIter = length(objectiveHistory);
    history.nTurbinesBest = sum(xBest);
    history.finalDetails = finalDetails;

end