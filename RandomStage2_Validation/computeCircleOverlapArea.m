function overlapArea = computeCircleOverlapArea(radius1, radius2, distance)
% computeCircleOverlapArea 計算兩個圓的重疊面積
%
% 輸入：
%   radius1   第一個圓半徑，這裡是 wake radius Rw
%   radius2   第二個圓半徑，這裡是 rotor radius R
%   distance  兩個圓心距離，這裡是 lateral offset d_perp
%
% 輸出：
%   overlapArea  兩圓重疊面積
%
% 對應 3.3 節中的 A_ij^ov

    r1 = radius1;
    r2 = radius2;
    d = distance;

    %% 1. 完全沒有重疊

    if d >= r1 + r2

        overlapArea = 0;
        return;

    end

    %% 2. 其中一個圓完全包含在另一個圓裡

    if d <= abs(r1 - r2)

        smallerRadius = min(r1, r2);
        overlapArea = pi * smallerRadius^2;
        return;

    end

    %% 3. 部分重疊

    term1 = r1^2 * acos((d^2 + r1^2 - r2^2) / (2 * d * r1));
    term2 = r2^2 * acos((d^2 + r2^2 - r1^2) / (2 * d * r2));

    term3 = 0.5 * sqrt( ...
        (-d + r1 + r2) * ...
        ( d + r1 - r2) * ...
        ( d - r1 + r2) * ...
        ( d + r1 + r2));

    overlapArea = term1 + term2 - term3;

end