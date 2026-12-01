function terrain = loadTerrain(params)
% loadTerrain 讀取地形圖片，並產生可行區域、邊界與候選風機位置
%
% 輸入：
%   params.imageFile              地形圖片檔名，例如 'try.jpg'
%   params.imageThreshold         二值化門檻值
%   params.candidateSpacingPixel  候選點取樣間距，原始 code 使用 15
%   params.coordinateScale        座標放大倍率，原始 code 使用 10
%
% 輸出：
%   terrain.bw                    可行區域 binary image
%   terrain.boundaries            可行區域邊界
%   terrain.candidateLocations    候選風機座標，已放大到實際座標尺度
%   terrain.candidateLocationsPixel 候選風機座標，圖片 pixel 尺度
%   terrain.imageSize             圖片尺寸
%   terrain.scale                 座標放大倍率

    %% 1. 讀取地形圖片

    imageFile = params.imageFile;

    if ~isfile(imageFile)
        error('找不到地形圖片檔案：%s', imageFile);
    end

    img = imread(imageFile);

    %% 2. 將圖片轉成灰階圖

    % 如果是彩色圖，先轉成灰階
    if ndims(img) == 3
        imgGray = rgb2gray(img);
    else
        imgGray = img;
    end

    %% 3. 將灰階圖轉成二值圖

    % 原始 code 使用 im2bw(r, 0.2)
    % 新版使用 imbinarize，但結果概念相同
    bw = imbinarize(imgGray, params.imageThreshold);

    %% 4. 清除圖片外圍不需要的區域
    % 這段先保留原始 code 的寫法，讓新版結果盡量和舊版一致
    %
    % 原始 code：
    % for j = 1:n
    %     for i = 1:m
    %         if j <= 134 || j >= 488
    %             if i <= 87 || i >= 329
    %                 bw(:,j)=0;
    %                 bw(i,:)=0;
    %             end
    %         end
    %     end
    % end

    [m, n] = size(bw);

    for j = 1:n
        for i = 1:m
            if j <= 134 || j >= 488
                if i <= 87 || i >= 329
                    bw(:, j) = 0;
                    bw(i, :) = 0;
                end
            end
        end
    end

    %% 5. 形態學處理
    % 原始 code：
    % bww = bwareaopen(~bw, 500);
    % se = strel('disk', 3);
    % bwww = imclose(bww, se);
    % bw = ~bwww;

    bww = bwareaopen(~bw, 500);
    se = strel('disk', 3);
    bwww = imclose(bww, se);
    bw = ~bwww;

    %% 6. 找出可行區域邊界

    boundaries = bwboundaries(bw);

    %% 7. 產生候選風機位置
    % 原始 code 是每隔 15 pixel 掃描一次：
    % for j = 1:15:n
    %     for i = 1:15:m
    %         if bw(i,j) == 1
    %             loc = [loc; i,j];
    %         end
    %     end
    % end

    spacing = params.candidateSpacingPixel;

    candidateLocationsPixel = [];

    for j = 1:spacing:n
        for i = 1:spacing:m
            if bw(i, j) == 1
                candidateLocationsPixel = [candidateLocationsPixel; i, j];
            end
        end
    end

    %% 8. 將圖片座標轉成實際座標尺度

    scale = params.coordinateScale;
    candidateLocations = scale .* candidateLocationsPixel;

    %% 9. 整理輸出成 terrain struct

    terrain.bw = bw;
    terrain.boundaries = boundaries;

    terrain.candidateLocationsPixel = candidateLocationsPixel;
    terrain.candidateLocations = candidateLocations;

    terrain.imageSize = [m, n];
    terrain.scale = scale;
    terrain.imageFile = imageFile;

end