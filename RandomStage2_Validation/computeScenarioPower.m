function [totalPower, turbinePower] = computeScenarioPower(turbineIndexList, coordinateList, windSpeed, windDirection, params)
% computeScenarioPower 計算單一風況下的風場總發電量與各風機發電量
%
% 對應論文：
%   3.3 Wake Loss Model for Turbine Interactions
%
% 輸入：
%   turbineIndexList   排序後的風機 index，binary 階段用來對應候選點
%   coordinateList     排序後的風機座標 [row, column]
%   windSpeed          目前風況的入流風速 U
%   windDirection      目前風況的風向 theta
%   params             參數設定
%
% 輸出：
%   totalPower         此風況下整個風場的總發電量
%   turbinePower       此風況下每台風機的發電量

    %#ok<NASGU>
    % turbineIndexList 目前在此函式內不直接使用。
    % binary 階段會在 evaluateWindFarmBinary.m 中用它把 turbinePower 加回原候選點。

    %% 1. 初始化

    nTurbine = size(coordinateList, 1);

    turbinePower = zeros(1, nTurbine);
    effectiveWindSpeed = zeros(1, nTurbine);

    if nTurbine == 0
        totalPower = 0;
        return;
    end

    %% 2. 逐台計算有效風速與發電量

    for i = 1:nTurbine

        wakeDeficits = [];

        downstreamTurbine = coordinateList(i, :);

        %% 2.1 檢查所有上游風機對第 i 台風機的影響

        for j = 1:i-1

            upstreamTurbine = coordinateList(j, :);

            %% 根據 params.wakeModelMethod 選擇 wake model

            if isfield(params, 'wakeModelMethod') && strcmpi(params.wakeModelMethod, 'old')

                % 舊版 checkWakeCone + computeWindDef 邏輯
                isInsideWake = isInWakeConeOldLogic(upstreamTurbine, downstreamTurbine, windDirection, params);

                if isInsideWake
                    wakeDeficit = computeWakeDeficitOldLogic(upstreamTurbine, downstreamTurbine);
                else
                    wakeDeficit = 0;
                end

            elseif isfield(params, 'wakeModelMethod') && strcmpi(params.wakeModelMethod, 'partialOverlap')

                % 3.3 節 Jensen partial-overlap wake model
                wakeDeficit = computeWakeDeficitPartialOverlap(upstreamTurbine, downstreamTurbine, windDirection, params);

            else

                % 新版 binary wake cone model
                isInsideWake = isInWakeCone(upstreamTurbine, downstreamTurbine, windDirection, params);

                if isInsideWake
                    wakeDeficit = computeWakeDeficit(upstreamTurbine, downstreamTurbine, params);
                else
                    wakeDeficit = 0;
                end

            end

            %% 2.2 若有 wake deficit，就加入列表

            if wakeDeficit > 0
                wakeDeficits = [wakeDeficits, wakeDeficit];
            end

        end

        %% 2.3 多個 wake deficit 使用 root-sum-square 疊加
        % 對應：
        %   Delta_j = min(1, sqrt(sum_i delta_ij^2))

        %totalWakeDeficit = norm(wakeDeficits);

        %totalWakeDeficit = min(1, totalWakeDeficit);


        %% 2.3 多個 wake deficit 使用 root-sum-square 疊加
        % 原始 wake deficit：
        %   Delta_j = sqrt(sum_i delta_ij^2)
        
        baseWakeDeficit = norm(wakeDeficits);
        
        % Wake strength scaling factor
        % 若沒有設定，預設為 1.0
        if isfield(params, 'wakeStrengthFactor')
            wakeStrengthFactor = params.wakeStrengthFactor;
        else
            wakeStrengthFactor = 1.0;
        end
        
        % 加強 / 減弱整體 wake effect
        totalWakeDeficit = wakeStrengthFactor * baseWakeDeficit;
        
        if totalWakeDeficit >= 1
            fprintf('CLIPPED: %.4f\n', totalWakeDeficit);
        end
        

        % 總 wake deficit 最大為 1
        totalWakeDeficit = min(1, totalWakeDeficit);

        %% 2.4 有效風速
        % 對應：
        %   u_j = U * (1 - Delta_j)

        effectiveWindSpeed(i) = windSpeed * (1 - totalWakeDeficit);

        effectiveWindSpeed(i) = max(effectiveWindSpeed(i), 0);

        %% 2.5 單台風機功率
        % 對應 3.4 節 power curve：
        %   P_i = P(u_i)

        turbinePower(i) = turbinePowerCurve(effectiveWindSpeed(i), params);

    end

    %% 3. 此風況下總發電量

    totalPower = params.operatingPeriodDuration * sum(turbinePower);

end