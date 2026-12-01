function [wakeDeficit, overlapRatio, dParallel, dPerp] = computeWakeDeficitPartialOverlap(upstreamTurbine, downstreamTurbine, windDirection, params)
% computeWakeDeficitPartialOverlap
% 使用 3.3 節 Jensen partial-overlap wake model 計算 wake deficit
%
% 對應論文公式：
%   e(theta)        = (cos theta, sin theta)
%   e_perp(theta)   = (-sin theta, cos theta)
%
%   d_parallel_ij   = (p_j - p_i)^T e(theta)
%   d_perp_ij       = |(p_j - p_i)^T e_perp(theta)|
%
%   Rw(d)           = R + k d
%   omega_ij        = A_overlap / (pi R^2)
%
%   delta_ij        = omega_ij * 2a / (1 + k d_parallel / R)^2
%
% 其中：
%   2a = 1 - sqrt(1 - CT)
%
% 輸入座標格式：
%   upstreamTurbine   = [row, column]
%   downstreamTurbine = [row, column]
%
% 注意：
%   MATLAB 影像座標 row 往下、column 往右。
%   為了符合數學座標，我們使用：
%       x = column
%       y = -row

    %% 1. 讀取參數

    CT = params.CT;
    R = params.rotorRadius;
    k = params.wakeDecay;

    %% 2. 將影像座標轉成數學座標

    xi = upstreamTurbine(2);
    yi = -upstreamTurbine(1);

    xj = downstreamTurbine(2);
    yj = -downstreamTurbine(1);

    dx = xj - xi;
    dy = yj - yi;

    %% 3. 建立風向單位向量

    theta = deg2rad(windDirection);

    eWind = [cos(theta), sin(theta)];
    ePerp = [-sin(theta), cos(theta)];

    %% 4. 計算沿風向距離與側向距離

    displacement = [dx, dy];

    dParallel = dot(displacement, eWind);
    dPerp = abs(dot(displacement, ePerp));

    %% 5. 如果 downstreamTurbine 不在下游，沒有 wake 影響

    if dParallel <= 0
        wakeDeficit = 0;
        overlapRatio = 0;
        return;
    end

    %% 6. 計算下游距離 dParallel 處的 wake 半徑

    wakeRadius = R + k * dParallel;

    %% 7. 計算 wake cross-section 與 rotor disk 的重疊比例 omega

    overlapArea = computeCircleOverlapArea(wakeRadius, R, dPerp);

    rotorArea = pi * R^2;

    overlapRatio = overlapArea / rotorArea;

    % 避免數值誤差導致超出 [0, 1]
    overlapRatio = max(0, min(1, overlapRatio));

    %% 8. 計算 Jensen velocity deficit

    twoA = 1 - sqrt(1 - CT);

    wakeDeficit = overlapRatio * twoA / (1 + k * dParallel / R)^2;

end