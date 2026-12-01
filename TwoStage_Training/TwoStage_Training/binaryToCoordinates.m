function coordinates = binaryToCoordinates(x, terrain)
% binaryToCoordinates 將 binary layout 轉成風機座標
%
% 對應原本的 bin2cor.m
%
% 輸入：
%   x        binary layout，1 表示放風機，0 表示不放
%   terrain  地形資料，包含所有候選風機位置
%
% 輸出：
%   coordinates  已選取風機的座標，格式為 [row, column]

    %% 1. 找出有放風機的位置

    selectedIndex = find(x ~= 0);

    %% 2. 從候選座標中取出對應位置

    coordinates = terrain.candidateLocations(selectedIndex, :);

    %% 3. 與原始 bin2cor.m 保持一致，將座標取整數

    coordinates = ceil(coordinates);

end