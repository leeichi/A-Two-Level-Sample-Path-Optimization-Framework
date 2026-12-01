function wakeTable = precomputeDiscreteWakeQuantities(wd, terrain, params)
% precomputeDiscreteWakeQuantities
% 預先計算離散候選點之間，在每一個風況情境下的 pairwise wake quantities。
%
% 對應 1.1 Precomputation of Discrete-Stage Pairwise Wake Quantities：
%   對每個 scenario ell，以及每一對候選點 i, j，預先計算
%       dParallel_ij^(ell), dPerp_ij^(ell), omega_ij^(ell), delta_ij^(ell)
%
% 輸入：
%   wd       風向矩陣，大小通常為 4 x nWindSample
%   terrain  必須包含 terrain.candidateLocations，大小 M x 2，[row, column]
%   params   wake model 參數
%
% 輸出：
%   wakeTable.delta(i,j,ell)        候選點 i 對候選點 j 的 wake deficit
%   wakeTable.overlapRatio(i,j,ell) 候選點 i 對候選點 j 的 overlap ratio omega
%   wakeTable.dParallel(i,j,ell)    沿風向距離
%   wakeTable.dPerp(i,j,ell)        側向距離
%
% 注意：
%   scenario ell 的順序必須和 evaluateWindFarmBinary.m 中的雙層迴圈一致：
%       for iwd = 1:size(wd,1)
%           for iws = 1:size(wd,2)
%               ell = ell + 1;
%           end
%       end

    if ~isfield(terrain, 'candidateLocations')
        error('terrain 必須包含 candidateLocations 欄位。');
    end

    if isfield(params, 'wakeModelMethod') && ~strcmpi(params.wakeModelMethod, 'partialOverlap')
        error(['precomputeDiscreteWakeQuantities 目前只對應 partialOverlap wake model。', ...
               ' 請確認 params.wakeModelMethod = ''partialOverlap''。']);
    end

    candidateLocations = terrain.candidateLocations;
    M = size(candidateLocations, 1);
    nScenario = numel(wd);

    delta = zeros(M, M, nScenario);
    overlapRatio = zeros(M, M, nScenario);
    dParallel = zeros(M, M, nScenario);
    dPerp = zeros(M, M, nScenario);

    windDirectionList = zeros(1, nScenario);

    fprintf('\n開始預先計算 pairwise wake table：M = %d, scenarios = %d\n', ...
        M, nScenario);

    precomputeTimer = tic;
    scenarioIndex = 0;

    for iwd = 1:size(wd, 1)
        for iws = 1:size(wd, 2)

            scenarioIndex = scenarioIndex + 1;
            currentWindDirection = wd(iwd, iws);
            windDirectionList(scenarioIndex) = currentWindDirection;

            for i = 1:M

                upstreamTurbine = candidateLocations(i, :);

                for j = 1:M

                    if i == j
                        continue;
                    end

                    downstreamTurbine = candidateLocations(j, :);

                    [delta(i,j,scenarioIndex), ...
                     overlapRatio(i,j,scenarioIndex), ...
                     dParallel(i,j,scenarioIndex), ...
                     dPerp(i,j,scenarioIndex)] = computeWakeDeficitPartialOverlap( ...
                        upstreamTurbine, downstreamTurbine, currentWindDirection, params);

                end
            end

            fprintf('  已完成 scenario %d / %d\n', scenarioIndex, nScenario);

        end
    end

    elapsedTime = toc(precomputeTimer);

    wakeTable = struct();
    wakeTable.delta = delta;
    wakeTable.overlapRatio = overlapRatio;
    wakeTable.dParallel = dParallel;
    wakeTable.dPerp = dPerp;
    wakeTable.windDirectionList = windDirectionList;
    wakeTable.nCandidate = M;
    wakeTable.nScenario = nScenario;
    wakeTable.elapsedTimeSeconds = elapsedTime;

    fprintf('pairwise wake table 預先計算完成：%.2f 秒 = %.2f 分鐘\n', ...
        elapsedTime, elapsedTime / 60);

end
