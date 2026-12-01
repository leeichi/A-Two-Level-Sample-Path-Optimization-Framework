function [xBest, history] = runPruningHeuristic(x0, wd, ws, terrain, params)
% runPruningHeuristic 執行 Stage 1 binary layout search
%
% params.phaseIMethod:
%   'power' = 原本方法，移除累積發電量最低的風機
%   'delta' = Algorithm 1 Phase I，移除 Delta_m 最小的風機

    if ~isfield(params, 'phaseIMethod')
        params.phaseIMethod = 'delta';
    end
    
    phaseITimer = tic;

    switch lower(params.phaseIMethod)

        case 'power'

            [xBest, history] = runPruningByLowestPower(x0, wd, ws, terrain, params);

        case 'delta'

            [xBest, history] = runPruningByDeltaDeletion(x0, wd, ws, terrain, params);

        otherwise

            error('未知的 params.phaseIMethod：%s', params.phaseIMethod);

    end
    phaseITime = toc(phaseITimer);
    %% Phase II restricted neighborhood improvement

    phaseIIHistory = [];
    phaseIITime = 0;
    if isfield(params, 'usePhaseIINeighborhood') && params.usePhaseIINeighborhood
        phaseIITimer = tic;

        [xBest, bestObjective, phaseIIHistory] = runRestrictedNeighborhoodImprovement(xBest, wd, ws, terrain, params);
        
        phaseIITime = toc(phaseIITimer);

        [~, ~, finalDetails] = evaluateWindFarmBinary(xBest, wd, ws, terrain, params);

        history.bestObjective = bestObjective;
        history.nTurbinesBest = sum(xBest);
        history.finalDetails = finalDetails;

    end

    history.phaseIMethod = params.phaseIMethod;
    history.phaseIIHistory = phaseIIHistory;
    
    history.timing.phaseITimeSeconds = phaseITime;
    history.timing.phaseIITimeSeconds = phaseIITime;
    history.timing.stage1TotalTimeSeconds = phaseITime + phaseIITime;

    fprintf('Stage 1 Phase I 時間：%.2f 秒 = %.2f 分鐘\n', ...
        phaseITime, phaseITime / 60);

    fprintf('Stage 1 Phase II 時間：%.2f 秒 = %.2f 分鐘\n', ...
        phaseIITime, phaseIITime / 60);

    fprintf('Stage 1 總時間：%.2f 秒 = %.2f 分鐘\n', ...
        phaseITime + phaseIITime, (phaseITime + phaseIITime) / 60);

end