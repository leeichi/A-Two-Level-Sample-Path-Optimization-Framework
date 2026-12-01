function isFeasible = isBinaryLayoutFeasible(x, terrain, params)
% isBinaryLayoutFeasible
% 檢查 binary layout 是否符合離散階段的可行性限制。
%
% 目前檢查：
%
%   1. 至少有一台風機
%   2. 風機間距 >= params.minTurbineDistance
%
% 注意：
% 候選點本身已經由 loadTerrain.m 從 terrain.bw == 1 的可行區域產生，
% 所以這裡不需要再檢查 land mask。

    selectedIndex = find(x == 1);

    %% 1. 至少要有一台風機

    if isempty(selectedIndex)
        isFeasible = false;
        return;
    end

    %% 2. 檢查風機間距

    selectedCoordinates = terrain.candidateLocations(selectedIndex, :);

    if size(selectedCoordinates, 1) >= 2

        minimumDistance = min(pdist(selectedCoordinates, 'euclidean'));

        if minimumDistance < params.minTurbineDistance
            isFeasible = false;
            return;
        end

    end

    %% 3. 通過檢查

    isFeasible = true;

end