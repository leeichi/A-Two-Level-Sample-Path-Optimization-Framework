function [xBest, bestObjective, phaseIIHistory] = runRestrictedNeighborhoodImprovement(xStart, wd, ws, terrain, params)
% runRestrictedNeighborhoodImprovement
% Algorithm 1 Phase II：restricted neighborhood improvement
%
% This version supports two heuristic accelerations:
%
%   (2) Screened-neighborhood RAD
%       If params.useScreenedNeighborhood = true, the swap neighborhood is
%       restricted to the top K promising inactive candidate points.
%
%   (3) Two-sample move evaluation
%       If params.useTwoSampleMoveEvaluation = true, candidate moves are
%       first evaluated on a smaller scenario subset Xi_m0.  Only the top L
%       moves are reevaluated on the full training scenario set Xi_m, and
%       the final acceptance decision is based on the full-sample objective.
%
% Recommended clean tests:
%   1.1 only:
%       useWakePrecompute = true, useScreenedNeighborhood = false,
%       useTwoSampleMoveEvaluation = false.
%
%   1.1 + 2:
%       useWakePrecompute = true, useScreenedNeighborhood = true,
%       useTwoSampleMoveEvaluation = false.
%
%   1.1 + 3:
%       useWakePrecompute = true, useScreenedNeighborhood = false,
%       useTwoSampleMoveEvaluation = true.
%
%   1.1 + 2 + 3:
%       useWakePrecompute = true, useScreenedNeighborhood = true,
%       useTwoSampleMoveEvaluation = true.

    %% 1. Read Phase II parameters

    if isfield(params, 'phaseIITolerance')
        tolerance = params.phaseIITolerance;
    else
        tolerance = 0;
    end

    if isfield(params, 'phaseIIMaxIterations')
        maxIterations = params.phaseIIMaxIterations;
    else
        maxIterations = 20;
    end

    if isfield(params, 'useScreenedNeighborhood')
        useScreenedNeighborhood = params.useScreenedNeighborhood;
    else
        useScreenedNeighborhood = false;
    end

    if isfield(params, 'screenedNeighborhoodK')
        K = params.screenedNeighborhoodK;
    else
        K = 10;
    end

    if isfield(params, 'useTwoSampleMoveEvaluation')
        useTwoSampleMoveEvaluation = params.useTwoSampleMoveEvaluation;
    else
        useTwoSampleMoveEvaluation = false;
    end

    if isfield(params, 'twoSampleScenarioCount')
        twoSampleScenarioCount = params.twoSampleScenarioCount;
    else
        twoSampleScenarioCount = min(numel(wd), 40);
    end

    if isfield(params, 'twoSampleTopL')
        twoSampleTopL = params.twoSampleTopL;
    else
        twoSampleTopL = 5;
    end

    %% 2. Prepare smaller scenario subset for two-sample evaluation

    wdSmall = [];
    wsSmall = [];
    terrainSmall = [];
    paramsSmall = params;
    paramsSmall.useLayoutCache = false;  % preliminary m0 values must not reuse full-sample cache

    twoSampleActualScenarioCount = 0;
    twoSampleSamplesPerRegime = 0;

    if useTwoSampleMoveEvaluation

        [wdSmall, wsSmall, terrainSmall, twoSampleActualScenarioCount, twoSampleSamplesPerRegime] = ...
            buildTwoSampleSubset(wd, ws, terrain, paramsSmall, twoSampleScenarioCount);

        fprintf('\nTwo-sample move evaluation enabled: requested m0 = %d, actual m0 = %d, samples/regime = %d, top L = %d\n', ...
            twoSampleScenarioCount, twoSampleActualScenarioCount, twoSampleSamplesPerRegime, twoSampleTopL);

    end

    %% 3. Initialize current layout

    xCurrent = xStart(:)';

    [currentObjective, ~, currentDetails] = evaluateWindFarmBinary(xCurrent, wd, ws, terrain, params);

    objectiveHistory = currentObjective;
    nTurbineHistory = sum(xCurrent);
    annualEnergyHistory = currentDetails.annualEnergy;
    meanScenarioEnergyHistory = currentDetails.meanScenarioEnergy;
    costHistory = currentDetails.cost;
    moveHistory = strings(1, 0);

    % Diagnostic counters per Phase II iteration.
    deletionEvalHistory = [];
    additionEvalHistory = [];
    swapEvalHistory = [];
    fullSwapCandidateHistory = [];
    screenedSwapCandidateHistory = [];
    KEffectiveHistory = [];

    twoSampleCandidateCountHistory = [];
    twoSampleTopLEffectiveHistory = [];
    twoSampleFullConfirmationHistory = [];
    twoSamplePrelimDeletionEvalHistory = [];
    twoSamplePrelimAdditionEvalHistory = [];
    twoSamplePrelimSwapEvalHistory = [];

    fprintf('\n========== Phase II Restricted Neighborhood Improvement ==========' );
    fprintf('\nPhase II 初始：風機數量 = %d，CEEP = %.12e\n', ...
        sum(xCurrent), currentObjective);

    if useScreenedNeighborhood
        fprintf('Phase II 使用 screened-neighborhood：K = %d\n', K);
    else
        fprintf('Phase II 使用 full-neighborhood。\n');
    end

    if useTwoSampleMoveEvaluation
        fprintf('Phase II 使用 two-sample move evaluation：m0 = %d, L = %d\n', ...
            twoSampleActualScenarioCount, twoSampleTopL);
    end

    %% 4. Start Phase II local improvement

    for iter = 1:maxIterations

        activeIndex = find(xCurrent == 1);
        inactiveIndex = find(xCurrent == 0);

        bestNeighbor = xCurrent;
        bestNeighborObjective = currentObjective;
        bestMoveDescription = "none";

        deletionEvalCount = 0;
        additionEvalCount = 0;
        swapEvalCount = 0;
        fullConfirmationEvalCount = 0;

        fullSwapCandidateCount = length(activeIndex) * length(inactiveIndex);
        screenedSwapCandidateCount = fullSwapCandidateCount;
        KEffective = length(inactiveIndex);

        if useTwoSampleMoveEvaluation

            %% 4A. Two-sample evaluation branch
            % Step 1: Generate candidate move set.
            % Step 2: Evaluate each candidate using Xi_m0.
            % Step 3: Select the top L candidates by preliminary CEEP.
            % Step 4: Reevaluate only top L candidates using full Xi_m.
            % Step 5: Accept the best full-sample improving move.

            candidateLayouts = {};
            candidateDescriptions = {};
            candidatePrelimObjectives = [];
            candidateTypes = {};

            prelimDeletionEvalCount = 0;
            prelimAdditionEvalCount = 0;
            prelimSwapEvalCount = 0;

            %% 4A.1 Deletion candidates

            for ii = 1:length(activeIndex)

                idxRemove = activeIndex(ii);

                xTrial = xCurrent;
                xTrial(idxRemove) = 0;

                if ~isBinaryLayoutFeasible(xTrial, terrain, params)
                    continue;
                end

                [prelimObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wdSmall, wsSmall, terrainSmall, paramsSmall);
                prelimDeletionEvalCount = prelimDeletionEvalCount + 1;

                candidateLayouts{end + 1} = xTrial; %#ok<AGROW>
                candidateDescriptions{end + 1} = "delete " + string(idxRemove); %#ok<AGROW>
                candidatePrelimObjectives(end + 1) = prelimObjective; %#ok<AGROW>
                candidateTypes{end + 1} = 'delete'; %#ok<AGROW>

            end

            %% 4A.2 Addition screening
            % If screened-neighborhood is on, use preliminary m0 values to
            % select U_K(b).  If it is off, use all inactive points.

            additionScores = [];

            for jj = 1:length(inactiveIndex)

                idxAdd = inactiveIndex(jj);

                xTrial = xCurrent;
                xTrial(idxAdd) = 1;

                if ~isBinaryLayoutFeasible(xTrial, terrain, params)
                    continue;
                end

                [prelimObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wdSmall, wsSmall, terrainSmall, paramsSmall);
                prelimAdditionEvalCount = prelimAdditionEvalCount + 1;

                additionScore = prelimObjective;
                additionScores = [additionScores; idxAdd, prelimObjective, additionScore]; %#ok<AGROW>

            end

            if isempty(additionScores)
                topAddCandidates = [];
                KEffective = 0;
            else
                additionScores = sortrows(additionScores, 2);  % smaller preliminary CEEP is better

                if useScreenedNeighborhood
                    KEffective = min(K, size(additionScores, 1));
                    topAddCandidates = additionScores(1:KEffective, 1)';
                else
                    KEffective = size(additionScores, 1);
                    topAddCandidates = additionScores(:, 1)';
                end

                % Addition candidates included in the move set.
                for rr = 1:KEffective

                    idxAdd = additionScores(rr, 1);
                    prelimObjective = additionScores(rr, 2);

                    xTrial = xCurrent;
                    xTrial(idxAdd) = 1;

                    candidateLayouts{end + 1} = xTrial; %#ok<AGROW>
                    candidateDescriptions{end + 1} = "add " + string(idxAdd); %#ok<AGROW>
                    candidatePrelimObjectives(end + 1) = prelimObjective; %#ok<AGROW>
                    candidateTypes{end + 1} = 'add'; %#ok<AGROW>

                end
            end

            %% 4A.3 Swap candidates
            % Full version: active x inactive.
            % Screened version: active x U_K(b).

            if useScreenedNeighborhood
                inactiveForSwap = topAddCandidates;
            else
                inactiveForSwap = inactiveIndex;
            end

            screenedSwapCandidateCount = length(activeIndex) * length(inactiveForSwap);

            for ii = 1:length(activeIndex)

                idxRemove = activeIndex(ii);

                for jj = 1:length(inactiveForSwap)

                    idxAdd = inactiveForSwap(jj);

                    xTrial = xCurrent;
                    xTrial(idxRemove) = 0;
                    xTrial(idxAdd) = 1;

                    if ~isBinaryLayoutFeasible(xTrial, terrain, params)
                        continue;
                    end

                    [prelimObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wdSmall, wsSmall, terrainSmall, paramsSmall);
                    prelimSwapEvalCount = prelimSwapEvalCount + 1;

                    candidateLayouts{end + 1} = xTrial; %#ok<AGROW>
                    candidateDescriptions{end + 1} = ...
                        "swap remove " + string(idxRemove) + " add " + string(idxAdd); %#ok<AGROW>
                    candidatePrelimObjectives(end + 1) = prelimObjective; %#ok<AGROW>
                    candidateTypes{end + 1} = 'swap'; %#ok<AGROW>

                end
            end

            %% 4A.4 Select top L preliminary moves and confirm by full sample

            nCandidates = numel(candidatePrelimObjectives);

            if nCandidates > 0

                [~, sortedCandidateOrder] = sort(candidatePrelimObjectives, 'ascend');
                topLEffective = min(twoSampleTopL, nCandidates);
                topCandidateOrder = sortedCandidateOrder(1:topLEffective);

                for cc = 1:topLEffective

                    candidateIndex = topCandidateOrder(cc);
                    xTrial = candidateLayouts{candidateIndex};

                    [trialObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wd, ws, terrain, params);
                    fullConfirmationEvalCount = fullConfirmationEvalCount + 1;

                    if trialObjective < bestNeighborObjective - tolerance

                        bestNeighbor = xTrial;
                        bestNeighborObjective = trialObjective;
                        bestMoveDescription = candidateDescriptions{candidateIndex};

                    end
                end

            else

                topLEffective = 0;

            end

            % For compatibility with previous diagnostic fields, store the
            % preliminary counts in deletion/addition/swap histories.
            deletionEvalCount = prelimDeletionEvalCount;
            additionEvalCount = prelimAdditionEvalCount;
            swapEvalCount = prelimSwapEvalCount;

            twoSampleCandidateCountHistory(end + 1) = nCandidates; %#ok<AGROW>
            twoSampleTopLEffectiveHistory(end + 1) = topLEffective; %#ok<AGROW>
            twoSampleFullConfirmationHistory(end + 1) = fullConfirmationEvalCount; %#ok<AGROW>
            twoSamplePrelimDeletionEvalHistory(end + 1) = prelimDeletionEvalCount; %#ok<AGROW>
            twoSamplePrelimAdditionEvalHistory(end + 1) = prelimAdditionEvalCount; %#ok<AGROW>
            twoSamplePrelimSwapEvalHistory(end + 1) = prelimSwapEvalCount; %#ok<AGROW>

            fprintf(['Phase II 第 %d 輪 two-sample：prelim delete = %d, prelim add = %d, ', ...
                     'prelim swap = %d, candidates = %d, full confirmations = %d\n'], ...
                iter, prelimDeletionEvalCount, prelimAdditionEvalCount, prelimSwapEvalCount, ...
                nCandidates, fullConfirmationEvalCount);

        else

            %% 4B. Original or screened full-sample evaluation branch

            %% 4B.1 Deletion neighborhood N^-(b)

            for ii = 1:length(activeIndex)

                idxRemove = activeIndex(ii);

                xTrial = xCurrent;
                xTrial(idxRemove) = 0;

                if ~isBinaryLayoutFeasible(xTrial, terrain, params)
                    continue;
                end

                [trialObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wd, ws, terrain, params);
                deletionEvalCount = deletionEvalCount + 1;

                if trialObjective < bestNeighborObjective - tolerance

                    bestNeighbor = xTrial;
                    bestNeighborObjective = trialObjective;
                    bestMoveDescription = "delete " + string(idxRemove);

                end

            end

            %% 4B.2 Addition screening and addition neighborhood

            topAddCandidates = inactiveIndex;
            KEffective = length(inactiveIndex);

            if useScreenedNeighborhood

                additionScores = [];

                for jj = 1:length(inactiveIndex)

                    idxAdd = inactiveIndex(jj);

                    xTrial = xCurrent;
                    xTrial(idxAdd) = 1;

                    if ~isBinaryLayoutFeasible(xTrial, terrain, params)
                        continue;
                    end

                    [trialObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wd, ws, terrain, params);
                    additionEvalCount = additionEvalCount + 1;

                    additionScore = trialObjective - currentObjective;
                    additionScores = [additionScores; idxAdd, trialObjective, additionScore]; %#ok<AGROW>

                end

                if isempty(additionScores)
                    topAddCandidates = [];
                    KEffective = 0;
                else
                    additionScores = sortrows(additionScores, 2);
                    KEffective = min(K, size(additionScores, 1));
                    topAddCandidates = additionScores(1:KEffective, 1)';

                    % Restricted addition neighborhood N_K^+(b).
                    % The top-K additions have already been evaluated above.
                    for rr = 1:KEffective

                        idxAdd = additionScores(rr, 1);
                        trialObjective = additionScores(rr, 2);

                        if trialObjective < bestNeighborObjective - tolerance

                            xTrial = xCurrent;
                            xTrial(idxAdd) = 1;

                            bestNeighbor = xTrial;
                            bestNeighborObjective = trialObjective;
                            bestMoveDescription = "add " + string(idxAdd);

                        end

                    end
                end

            else

                % Original full addition neighborhood N^+(b).
                for jj = 1:length(inactiveIndex)

                    idxAdd = inactiveIndex(jj);

                    xTrial = xCurrent;
                    xTrial(idxAdd) = 1;

                    if ~isBinaryLayoutFeasible(xTrial, terrain, params)
                        continue;
                    end

                    [trialObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wd, ws, terrain, params);
                    additionEvalCount = additionEvalCount + 1;

                    if trialObjective < bestNeighborObjective - tolerance

                        bestNeighbor = xTrial;
                        bestNeighborObjective = trialObjective;
                        bestMoveDescription = "add " + string(idxAdd);

                    end

                end

            end

            %% 4B.3 Swap neighborhood

            if useScreenedNeighborhood
                inactiveForSwap = topAddCandidates;
            else
                inactiveForSwap = inactiveIndex;
            end

            screenedSwapCandidateCount = length(activeIndex) * length(inactiveForSwap);

            for ii = 1:length(activeIndex)

                idxRemove = activeIndex(ii);

                for jj = 1:length(inactiveForSwap)

                    idxAdd = inactiveForSwap(jj);

                    xTrial = xCurrent;
                    xTrial(idxRemove) = 0;
                    xTrial(idxAdd) = 1;

                    if ~isBinaryLayoutFeasible(xTrial, terrain, params)
                        continue;
                    end

                    [trialObjective, ~, ~] = evaluateWindFarmBinary(xTrial, wd, ws, terrain, params);
                    swapEvalCount = swapEvalCount + 1;

                    if trialObjective < bestNeighborObjective - tolerance

                        bestNeighbor = xTrial;
                        bestNeighborObjective = trialObjective;
                        bestMoveDescription = ...
                            "swap remove " + string(idxRemove) + ...
                            " add " + string(idxAdd);

                    end

                end

            end

        end

        %% 4C. Store diagnostic counters

        deletionEvalHistory(end + 1) = deletionEvalCount; %#ok<AGROW>
        additionEvalHistory(end + 1) = additionEvalCount; %#ok<AGROW>
        swapEvalHistory(end + 1) = swapEvalCount; %#ok<AGROW>
        fullSwapCandidateHistory(end + 1) = fullSwapCandidateCount; %#ok<AGROW>
        screenedSwapCandidateHistory(end + 1) = screenedSwapCandidateCount; %#ok<AGROW>
        KEffectiveHistory(end + 1) = KEffective; %#ok<AGROW>

        fprintf(['Phase II 第 %d 輪候選評估：delete = %d, add = %d, ', ...
                 'swap = %d, full swap candidates = %d, screened swap candidates = %d\n'], ...
            iter, deletionEvalCount, additionEvalCount, swapEvalCount, ...
            fullSwapCandidateCount, screenedSwapCandidateCount);

        %% 4D. Accept best neighbor or stop

        if bestNeighborObjective < currentObjective - tolerance

            xCurrent = bestNeighbor;
            currentObjective = bestNeighborObjective;

            [~, ~, currentDetails] = evaluateWindFarmBinary(xCurrent, wd, ws, terrain, params);

            objectiveHistory(end + 1) = currentObjective; %#ok<AGROW>
            nTurbineHistory(end + 1) = sum(xCurrent); %#ok<AGROW>
            annualEnergyHistory(end + 1) = currentDetails.annualEnergy; %#ok<AGROW>
            meanScenarioEnergyHistory(end + 1) = currentDetails.meanScenarioEnergy; %#ok<AGROW>
            costHistory(end + 1) = currentDetails.cost; %#ok<AGROW>
            moveHistory(end + 1) = bestMoveDescription; %#ok<AGROW>

            fprintf('Phase II 第 %d 輪：接受 move = %s，風機數量 = %d，CEEP = %.12e\n', ...
                iter, bestMoveDescription, sum(xCurrent), currentObjective);

        else

            fprintf('Phase II 第 %d 輪：沒有改善，停止。\n', iter);
            break;

        end

    end

    %% 5. Output results

    xBest = xCurrent;
    bestObjective = currentObjective;

    [~, ~, finalDetails] = evaluateWindFarmBinary(xBest, wd, ws, terrain, params);

    phaseIIHistory.objectiveHistory = objectiveHistory;
    phaseIIHistory.nTurbineHistory = nTurbineHistory;
    phaseIIHistory.annualEnergyHistory = annualEnergyHistory;
    phaseIIHistory.meanScenarioEnergyHistory = meanScenarioEnergyHistory;
    phaseIIHistory.costHistory = costHistory;
    phaseIIHistory.moveHistory = moveHistory;
    phaseIIHistory.finalDetails = finalDetails;

    phaseIIHistory.useScreenedNeighborhood = useScreenedNeighborhood;
    phaseIIHistory.screenedNeighborhoodK = K;
    phaseIIHistory.deletionEvalHistory = deletionEvalHistory;
    phaseIIHistory.additionEvalHistory = additionEvalHistory;
    phaseIIHistory.swapEvalHistory = swapEvalHistory;
    phaseIIHistory.fullSwapCandidateHistory = fullSwapCandidateHistory;
    phaseIIHistory.screenedSwapCandidateHistory = screenedSwapCandidateHistory;
    phaseIIHistory.KEffectiveHistory = KEffectiveHistory;
    phaseIIHistory.totalDeletionEvaluations = sum(deletionEvalHistory);
    phaseIIHistory.totalAdditionEvaluations = sum(additionEvalHistory);
    phaseIIHistory.totalSwapEvaluations = sum(swapEvalHistory);
    phaseIIHistory.totalFullSwapCandidates = sum(fullSwapCandidateHistory);
    phaseIIHistory.totalScreenedSwapCandidates = sum(screenedSwapCandidateHistory);

    phaseIIHistory.useTwoSampleMoveEvaluation = useTwoSampleMoveEvaluation;
    phaseIIHistory.twoSampleRequestedScenarioCount = twoSampleScenarioCount;
    phaseIIHistory.twoSampleActualScenarioCount = twoSampleActualScenarioCount;
    phaseIIHistory.twoSampleSamplesPerRegime = twoSampleSamplesPerRegime;
    phaseIIHistory.twoSampleTopL = twoSampleTopL;
    phaseIIHistory.twoSampleCandidateCountHistory = twoSampleCandidateCountHistory;
    phaseIIHistory.twoSampleTopLEffectiveHistory = twoSampleTopLEffectiveHistory;
    phaseIIHistory.twoSampleFullConfirmationHistory = twoSampleFullConfirmationHistory;
    phaseIIHistory.twoSamplePrelimDeletionEvalHistory = twoSamplePrelimDeletionEvalHistory;
    phaseIIHistory.twoSamplePrelimAdditionEvalHistory = twoSamplePrelimAdditionEvalHistory;
    phaseIIHistory.twoSamplePrelimSwapEvalHistory = twoSamplePrelimSwapEvalHistory;
    phaseIIHistory.totalTwoSampleCandidates = sum(twoSampleCandidateCountHistory);
    phaseIIHistory.totalTwoSampleFullConfirmations = sum(twoSampleFullConfirmationHistory);
    phaseIIHistory.totalTwoSamplePrelimDeletionEvaluations = sum(twoSamplePrelimDeletionEvalHistory);
    phaseIIHistory.totalTwoSamplePrelimAdditionEvaluations = sum(twoSamplePrelimAdditionEvalHistory);
    phaseIIHistory.totalTwoSamplePrelimSwapEvaluations = sum(twoSamplePrelimSwapEvalHistory);

    fprintf('Phase II 完成：風機數量 = %d，CEEP = %.12e\n', ...
        sum(xBest), bestObjective);

    if useScreenedNeighborhood
        fprintf('Screened-neighborhood summary：K = %d, swap eval = %d, full swap candidates = %d, screened swap candidates = %d\n', ...
            K, phaseIIHistory.totalSwapEvaluations, ...
            phaseIIHistory.totalFullSwapCandidates, ...
            phaseIIHistory.totalScreenedSwapCandidates);
    end

    if useTwoSampleMoveEvaluation
        fprintf('Two-sample summary：m0 = %d, L = %d, preliminary candidates = %d, full confirmations = %d\n', ...
            twoSampleActualScenarioCount, twoSampleTopL, ...
            phaseIIHistory.totalTwoSampleCandidates, ...
            phaseIIHistory.totalTwoSampleFullConfirmations);
    end

    fprintf('=================================================================\n\n');

end

function [wdSmall, wsSmall, terrainSmall, actualScenarioCount, samplesPerRegime] = ...
    buildTwoSampleSubset(wd, ws, terrain, params, requestedScenarioCount)
% buildTwoSampleSubset
% Build Xi_m0 from the current training scenario set Xi_m.
%
% In the current experiments, wd and ws are typically 4 x nWindSample.
% The full training size is m = numel(wd) = 4n.  If requestedScenarioCount
% is m0, this function keeps the first floor(m0 / 4) samples from each
% wind regime.  This preserves the four-regime structure.
%
% A separate wake table is built for the smaller subset so that
% scenarioIndex in evaluateWindFarmBinary matches the smaller wdSmall/wsSmall.

    nRegime = size(wd, 1);
    nSamplePerRegime = size(wd, 2);
    fullScenarioCount = numel(wd);

    if requestedScenarioCount >= fullScenarioCount
        samplesPerRegime = nSamplePerRegime;
    else
        samplesPerRegime = floor(requestedScenarioCount / nRegime);
        samplesPerRegime = max(1, samplesPerRegime);
        samplesPerRegime = min(samplesPerRegime, nSamplePerRegime);
    end

    wdSmall = wd(:, 1:samplesPerRegime);
    wsSmall = ws(:, 1:samplesPerRegime);

    actualScenarioCount = numel(wdSmall);

    terrainSmall = terrain;

    if isfield(params, 'useWakePrecompute') && params.useWakePrecompute
        terrainSmall.wakeTable = precomputeDiscreteWakeQuantities(wdSmall, terrain, params);
    else
        if isfield(terrainSmall, 'wakeTable')
            terrainSmall = rmfield(terrainSmall, 'wakeTable');
        end
    end

end
