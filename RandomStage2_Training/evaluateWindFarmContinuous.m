function [OF, details] = evaluateWindFarmContinuous(coordinates, wd, ws, terrain, params)
% evaluateWindFarmContinuous 計算連續座標 layout 的目標函式值
%
% 對應原本的 complex_terrain_continues.m
%
% 輸入：
%   coordinates  風機座標，格式為 [row, column]，使用實際座標尺度
%   wd           風向資料
%   ws           風速資料
%   terrain      地形資料
%   params       參數設定
%
% 輸出：
%   OF           目標函式值，越小越好
    details = struct();
    %% 1. 整理座標格式

    coordinates = round(coordinates);

    nTurbine = size(coordinates, 1);

    %% 2. 如果沒有風機，直接給懲罰值

    if nTurbine == 0
        OF = params.infeasiblePenalty;
        return;
    end

    %% 3. 檢查座標是否在圖片範圍內

    coordinatesPixel = round(coordinates ./ terrain.scale);

    rowIndex = coordinatesPixel(:, 1);
    colIndex = coordinatesPixel(:, 2);

    isOutsideImage = ...
        rowIndex < 1 | rowIndex > terrain.imageSize(1) | ...
        colIndex < 1 | colIndex > terrain.imageSize(2);

    if any(isOutsideImage)
        OF = params.infeasiblePenalty;
        return;
    end

    %% 4. 檢查風機是否都在可行地形內
    %
    % 對應原本：
    %   cor_im = round(cor./10);
    %   bw = topimage_read();
    %   cor_bw(aa)=bw(cor_im(aa,1),cor_im(aa,2));
    %   if min(cor_bw)==0
    %       OF = 1;
    %   end

    linearIndex = sub2ind(terrain.imageSize, rowIndex, colIndex);

    isFeasibleLocation = terrain.bw(linearIndex);

    if any(isFeasibleLocation == 0)
        OF = params.infeasiblePenalty;
        return;
    end

    %% 5. 檢查風機最小間距
    %
    % 對應原本：
    %   min(pdist(cor,'euclidean')) < 150

    if nTurbine >= 2
        minDistance = min(pdist(coordinates, 'euclidean'));

        if minDistance < params.minTurbineDistance
            OF = params.infeasiblePenalty;
            return;
        end
    end

    %% 6. 成本模型
    %
    % 對應原本：
    %   cost = N*(2/3+(1/3)*exp(-0.00174*(N^2)));

    cost = nTurbine * (2/3 + (1/3) * exp(-0.00174 * (nTurbine^2)));

    %% 7. 計算所有風況下的總發電量

    nScenario = numel(wd);
    energy = zeros(1, nScenario);

    scenarioIndex = 0;

    for iwd = 1:size(wd, 1)
        for iws = 1:size(wd, 2)

            scenarioIndex = scenarioIndex + 1;

            currentWindDirection = wd(iwd, iws);
            currentWindSpeed = ws(iwd, iws);

            % 依照目前風向，將連續座標風機由上游到下游排序
            if isfield(params, 'sortingMethod') && strcmpi(params.sortingMethod, 'old')
            
                [~, coordinateList] = sortTurbinesContinuousOldLogic(currentWindDirection, coordinates);
            
            else
            
                [~, coordinateList] = sortTurbinesContinuous(currentWindDirection, coordinates);
            
            end

            % 計算此風況下的總發電量
            [energy(scenarioIndex), ~] = computeScenarioPower([], coordinateList, currentWindSpeed, currentWindDirection, params);

        end
    end

    %% 8. 目標函式

    %% Sample average annual energy
    % 40 筆風況等權重：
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
end