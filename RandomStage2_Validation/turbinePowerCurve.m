function power = turbinePowerCurve(effectiveWindSpeed, params)
% turbinePowerCurve 計算單台風機在有效風速下的輸出功率
%
% 對應 3.4 節的分段式 power curve：
%
%   P(u) = 0,                                      0 <= u < u_ci
%
%   P(u) = P_r * ((u - u_ci) / (u_r - u_ci))^3,    u_ci <= u < u_r
%
%   P(u) = P_r,                                   u_r <= u <= u_co
%
%   P(u) = 0,                                     u > u_co
%
% 輸入：
%   effectiveWindSpeed  有效風速 u
%   params              參數設定，需包含：
%                       cutInSpeed
%                       ratedSpeed
%                       cutOutSpeed
%                       ratedPower
%
% 輸出：
%   power               單台風機功率輸出 P(u)

    %% 1. 取出 power curve 參數

    u = effectiveWindSpeed;

    cutInSpeed = params.cutInSpeed;
    ratedSpeed = params.ratedSpeed;
    cutOutSpeed = params.cutOutSpeed;
    ratedPower = params.ratedPower;

    %% 2. 基本檢查

    if ratedSpeed <= cutInSpeed
        error('ratedSpeed 必須大於 cutInSpeed。');
    end

    if cutOutSpeed < ratedSpeed
        error('cutOutSpeed 必須大於或等於 ratedSpeed。');
    end

    %% 3. 分段式 power curve

    if u < cutInSpeed

        power = 0;

    elseif u < ratedSpeed

        power = ratedPower * ((u - cutInSpeed) /(ratedSpeed - cutInSpeed))^3;

    elseif u <= cutOutSpeed

        power = ratedPower;

    else

        power = 0;

    end

end