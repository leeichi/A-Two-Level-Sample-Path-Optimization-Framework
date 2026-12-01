function plotWindFarmLayout(coordinates, terrain)
% plotWindFarmLayout 繪製地形圖與風機配置
%
% 對應原本 draw_lines.m
%
% 輸入：
%   coordinates  風機座標，格式為 [row, column]，使用實際座標尺度
%   terrain      地形資料，包含 binary image、boundary 與座標放大倍率

    %% 1. 顯示黑白地形

    imshow(terrain.bw);
    hold on;

    %% 2. 畫出地形邊界
    % 對應舊版：
    %   plot(b(:,2), b(:,1), 'g', 'LineWidth', 5);

    if isfield(terrain, 'boundaries') && ~isempty(terrain.boundaries)

        for k = 1:length(terrain.boundaries)

            boundary = terrain.boundaries{k};

            plot(boundary(:, 2), boundary(:, 1), ...
                'g', ...
                'LineWidth', 5);

        end

    end

    %% 3. 將實際座標轉回圖片 pixel 座標

    coordinatesPixel = round(coordinates ./ terrain.scale);

    %% 4. 畫出風機位置
    % 對應舊版：
    %   scatter(a(l,2), a(l,1), 10, 'filled');

    scatter(coordinatesPixel(:, 2), coordinatesPixel(:, 1), ...
        20, ...
        'filled');

    %% 5. 圖形設定

    axis image;
    title('風機配置圖');
    hold off;

end