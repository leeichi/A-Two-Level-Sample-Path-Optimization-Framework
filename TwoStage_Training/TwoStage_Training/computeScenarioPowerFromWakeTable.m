function [totalPower, turbinePower, effectiveWindSpeed] = computeScenarioPowerFromWakeTable(selectedIndex, windSpeed, scenarioIndex, wakeTable, params)
% computeScenarioPowerFromWakeTable
% 使用 precomputed wake table 計算單一風況下的 binary layout 發電量。
%
% 輸入：
%   selectedIndex   目前 layout 選到的候選點 index，例如 find(x == 1)
%   windSpeed       此 scenario 的入流風速 U
%   scenarioIndex   此 scenario 在 wakeTable 中的 index
%   wakeTable       precomputeDiscreteWakeQuantities.m 產生的結果
%   params          power curve 與時間長度參數
%
% 輸出：
%   totalPower          此風況下總發電量
%   turbinePower        selectedIndex 順序下，每台風機的發電量
%   effectiveWindSpeed  selectedIndex 順序下，每台風機的有效風速

    selectedIndex = selectedIndex(:)';
    nTurbine = numel(selectedIndex);

    turbinePower = zeros(1, nTurbine);
    effectiveWindSpeed = zeros(1, nTurbine);

    if nTurbine == 0
        totalPower = 0;
        return;
    end

    if scenarioIndex < 1 || scenarioIndex > wakeTable.nScenario
        error('scenarioIndex = %d 超出 wakeTable.nScenario = %d。', ...
            scenarioIndex, wakeTable.nScenario);
    end

    % deltaSub(a,b) 表示 selectedIndex(a) 對 selectedIndex(b) 的 wake deficit。
    deltaSub = wakeTable.delta(selectedIndex, selectedIndex, scenarioIndex);

    % 自己對自己不產生 wake effect。
    deltaSub(1:nTurbine+1:end) = 0;

    % 對每一個 downstream candidate j，把所有 upstream i 的 deficit 用 root-sum-square 疊加。
    % 因為 computeWakeDeficitPartialOverlap 對非下游點會回傳 0，這裡不需要再排序。
    % totalWakeDeficit = sqrt(sum(deltaSub.^2, 1));
    % totalWakeDeficit = min(1, totalWakeDeficit);


    % 原始 wake deficit
    baseWakeDeficit = sqrt(sum(deltaSub.^2, 1));
    
    % Wake strength scaling factor
    % 若沒有設定，預設為 1.0
    if isfield(params, 'wakeStrengthFactor')
        wakeStrengthFactor = params.wakeStrengthFactor;
    else
        wakeStrengthFactor = 1.0;
    end
    
    % 加強 / 減弱整體 wake effect
    totalWakeDeficit = wakeStrengthFactor * baseWakeDeficit;
    
    % 總 wake deficit 最大為 1
    totalWakeDeficit = min(1, totalWakeDeficit);


    effectiveWindSpeed = windSpeed * (1 - totalWakeDeficit);
    effectiveWindSpeed = max(effectiveWindSpeed, 0);

    for j = 1:nTurbine
        turbinePower(j) = turbinePowerCurve(effectiveWindSpeed(j), params);
    end

    totalPower = params.operatingPeriodDuration * sum(turbinePower);

end
