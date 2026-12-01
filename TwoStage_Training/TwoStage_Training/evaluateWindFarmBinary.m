function [OF, windPowers, details] = evaluateWindFarmBinary(x, wd, ws, terrain, params)
% evaluateWindFarmBinary 計算 binary layout 的目標函式值與各風機累積發電量
%
% 1.1 Precomputation 更新：
%   若 params.useWakePrecompute = true，且 terrain.wakeTable 已存在，
%   則 binary layout evaluation 會直接使用預先計算好的 pairwise wake deficit table，
%   不再重複計算 pairwise distances、overlap areas、wake deficits。
%
% 1.2 Layout cache 更新：
%   若 params.useLayoutCache = true，會先用 selected index set S(b) 作為 key，
%   檢查此 binary layout 是否已經被評估過。若已存在，直接回傳儲存的
%   OF、windPowers 和 details；若不存在，才實際計算並加入 cache。
%
% 輸入：
%   x        binary layout，1 表示放風機，0 表示不放
%   wd       風向資料
%   ws       風速資料
%   terrain  地形資料，包含候選風機位置；若使用預先計算，需包含 terrain.wakeTable
%   params   參數設定
%
% 輸出：
%   OF          目標函式值，越小越好
%   windPowers  每個候選位置的累積發電量
%   details     詳細資訊

    %% 1. 初始化

    x = x(:)';

    nCandidate = length(x);
    nTurbine = sum(x);

    windPowers = zeros(1, nCandidate);
    details = struct();

    % 是否使用 1.1 的 wake precomputation
    useWakePrecompute = isfield(params, 'useWakePrecompute') && params.useWakePrecompute;

    if useWakePrecompute
        if ~isfield(terrain, 'wakeTable')
            error(['params.useWakePrecompute = true，但 terrain.wakeTable 不存在。', ...
                   ' 請先在 runOneWindSample.m 中呼叫 precomputeDiscreteWakeQuantities。']);
        end

        if isfield(params, 'wakeModelMethod') && ~strcmpi(params.wakeModelMethod, 'partialOverlap')
            error('wake precomputation 目前只對應 params.wakeModelMethod = ''partialOverlap''。');
        end
    end

    %% 1.1 Layout cache：先檢查這個 binary layout 是否已經算過

    useLayoutCache = isfield(params, 'useLayoutCache') && params.useLayoutCache;

    if useLayoutCache

        if isfield(params, 'layoutCacheID')
            layoutCacheID = params.layoutCacheID;
        else
            % 若使用者沒有指定，至少用目前的風況尺寸建立一個簡單 ID。
            % 建議在 runOneWindSample.m 中明確設定 params.layoutCacheID。
            layoutCacheID = sprintf('default_%dx%d', size(wd, 1), size(wd, 2));
        end

        layoutKey = makeBinaryLayoutCacheKey(x);

        [cacheHit, cachedValue] = windFarmBinaryLayoutCache('get', layoutCacheID, layoutKey);

        if cacheHit
            OF = cachedValue.OF;
            windPowers = cachedValue.windPowers;
            details = cachedValue.details;

            details.usedLayoutCache = true;
            details.layoutCacheHit = true;
            details.layoutCacheKey = layoutKey;
            return;
        end

    else
        layoutCacheID = '';
        layoutKey = '';
    end

    % 如果沒有風機，直接給懲罰值
    if nTurbine == 0
        OF = params.infeasiblePenalty;

        details.nTurbine = 0;
        details.cost = 0;
        details.meanScenarioEnergy = 0;
        details.annualEnergy = 0;
        details.CEEP = OF;
        details.usedWakePrecompute = useWakePrecompute;
        details.usedLayoutCache = useLayoutCache;
        details.layoutCacheHit = false;
        details.layoutCacheKey = layoutKey;

        if useLayoutCache
            cacheValue = struct();
            cacheValue.OF = OF;
            cacheValue.windPowers = windPowers;
            cacheValue.details = details;
            windFarmBinaryLayoutCache('put', layoutCacheID, layoutKey, cacheValue);
        end

        return;
    end

    %% 2. 成本模型
    % 對應原本：
    % cost = N*(2/3+(1/3)*exp(-0.00174*(N^2)));

    cost = nTurbine * (2/3 + (1/3) * exp(-0.00174 * (nTurbine^2)));

    %% 3. 計算所有風況下的總發電量

    nScenario = numel(wd);
    energy = zeros(1, nScenario);

    scenarioIndex = 0;
    selectedIndex = find(x == 1);

    for iwd = 1:size(wd, 1)
        for iws = 1:size(ws, 2)

            scenarioIndex = scenarioIndex + 1;

            currentWindDirection = wd(iwd, iws);
            currentWindSpeed = ws(iwd, iws);

            if useWakePrecompute

                % ---------------------------------------------------------
                % 1.1 Precomputation 路徑：
                % 直接使用 wakeTable.delta(i,j,ell) 計算此 layout 的 wake loss。
                % 不需要排序，也不需要重算距離、overlap、wake deficit。
                % ---------------------------------------------------------
                [energy(scenarioIndex), powerThisScenario] = computeScenarioPowerFromWakeTable( ...
                    selectedIndex, currentWindSpeed, scenarioIndex, terrain.wakeTable, params);

                windPowers(selectedIndex) = windPowers(selectedIndex) + powerThisScenario;

            else

                % ---------------------------------------------------------
                % 原始路徑：每次 evaluation 都重新計算 pairwise wake quantities。
                % ---------------------------------------------------------

                % 依照目前風向，將已安裝風機由上游到下游排序
                if isfield(params, 'sortingMethod') && strcmpi(params.sortingMethod, 'old')

                    [turbineIndexList, coordinateList] = sortTurbinesBinaryOldLogic(currentWindDirection, x, terrain);

                else

                    [turbineIndexList, coordinateList] = sortTurbinesBinary(currentWindDirection, x, terrain);

                end

                % 計算此風況下的總發電量與各風機發電量
                [energy(scenarioIndex), powerThisScenario] = computeScenarioPower( ...
                    turbineIndexList, coordinateList, currentWindSpeed, currentWindDirection, params);

                % 累積每個候選位置的發電量
                windPowers(turbineIndexList) = windPowers(turbineIndexList) + powerThisScenario;

            end

        end
    end

    %% 4. 目標函式
    %% Sample average annual energy
    % Ebar_m(z) = H * mean(g(z, xi))

    meanScenarioEnergy = mean(energy);

    annualEnergy = params.operatingPeriodsPerYear * meanScenarioEnergy;

    %% CEEP objective
    % CEEP_m(z) = C(N) / Ebar_m(z)

    if annualEnergy <= 0
        OF = params.infeasiblePenalty;
    else
        OF = cost / annualEnergy;
    end

    details.nTurbine = nTurbine;
    details.cost = cost;
    details.meanScenarioEnergy = meanScenarioEnergy;
    details.annualEnergy = annualEnergy;
    details.CEEP = OF;
    details.usedWakePrecompute = useWakePrecompute;
    details.usedLayoutCache = useLayoutCache;
    details.layoutCacheHit = false;
    details.layoutCacheKey = layoutKey;

    %% 5. Layout cache：將新算出的結果存入 cache

    if useLayoutCache
        cacheValue = struct();
        cacheValue.OF = OF;
        cacheValue.windPowers = windPowers;
        cacheValue.details = details;

        windFarmBinaryLayoutCache('put', layoutCacheID, layoutKey, cacheValue);
    end

end
