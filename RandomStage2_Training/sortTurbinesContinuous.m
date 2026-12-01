function [order, coordinateList] = sortTurbinesContinuous(windDirection, coordinates)
% sortTurbinesContinuous 依照風向排序連續座標風機
%
% 風向定義：
%   0 度   = 風從西往東吹
%   90 度  = 風從南往北吹
%   180 度 = 風從東往西吹
%   270 度 = 風從北往南吹
%   角度逆時針增加
%
% 輸入：
%   windDirection  目前風向角度
%   coordinates    風機座標，格式為 [row, column]
%
% 輸出：
%   order           排序後的 index
%   coordinateList  排序後的風機座標

    %% 1. 如果沒有風機，直接回傳

    if isempty(coordinates)
        order = [];
        coordinateList = [];
        return;
    end

    %% 2. 將圖片座標轉成數學座標
    %
    % 原始座標格式：
    %   coordinates(:,1) = row，圖片向下為正
    %   coordinates(:,2) = column，圖片向右為正
    %
    % 數學座標：
    %   x 向右為正
    %   y 向上為正

    xCoord = coordinates(:, 2);
    yCoord = -coordinates(:, 1);

    %% 3. 建立風向向量

    theta = deg2rad(windDirection);

    windVectorX = cos(theta);
    windVectorY = sin(theta);

    %% 4. 計算投影值

    projectionValue = xCoord * windVectorX + yCoord * windVectorY;

    %% 5. 依照上游到下游排序

    [~, order] = sort(projectionValue, 'ascend');

    coordinateList = coordinates(order, :);

end