function [stop, options, optchanged] = stage2RelativeImprovementStop(optimvalues, options, flag, etaTol)
% stage2RelativeImprovementStop
% patternsearch 的 OutputFcn，用來實作 1.3 的 relative improvement stopping rule。
%
% 停止條件：
%   若某次 accepted improvement 的相對改善幅度小於 etaTol，則停止。
%
%   relImprove = (previousBestFval - currentBestFval) / max(abs(previousBestFval), eps)
%
% 注意：
%   只有在 currentBestFval 真的比 previousBestFval 小時才檢查。
%   若該 iteration 沒有改善，則不因 etaTol 停止，仍交給 patternsearch 原本規則處理。

    persistent previousBestFval lastRelativeImprovement triggered triggerIteration numberOfAcceptedImprovements

    stop = false;
    optchanged = false;

    switch flag

        case 'init'
            previousBestFval = optimvalues.fval;
            lastRelativeImprovement = NaN;
            triggered = false;
            triggerIteration = NaN;
            numberOfAcceptedImprovements = 0;

            saveStage2EtaStopInfo(triggered, triggerIteration, ...
                lastRelativeImprovement, numberOfAcceptedImprovements);

        case 'iter'
            currentBestFval = optimvalues.fval;

            % patternsearch 是 minimization，因此 fval 變小代表有改善。
            if currentBestFval < previousBestFval

                numberOfAcceptedImprovements = numberOfAcceptedImprovements + 1;

                lastRelativeImprovement = ...
                    (previousBestFval - currentBestFval) / max(abs(previousBestFval), eps);

                if lastRelativeImprovement < etaTol
                    stop = true;
                    triggered = true;
                    triggerIteration = optimvalues.iteration;
                end

                previousBestFval = currentBestFval;
            end

            saveStage2EtaStopInfo(triggered, triggerIteration, ...
                lastRelativeImprovement, numberOfAcceptedImprovements);

        case 'done'
            saveStage2EtaStopInfo(triggered, triggerIteration, ...
                lastRelativeImprovement, numberOfAcceptedImprovements);

            previousBestFval = [];
            lastRelativeImprovement = [];
            triggered = [];
            triggerIteration = [];
            numberOfAcceptedImprovements = [];
    end
end

function saveStage2EtaStopInfo(triggered, triggerIteration, lastRelativeImprovement, numberOfAcceptedImprovements)
% 將診斷資訊暫存在 appdata，讓 optimizeContinuousLayout 在 patternsearch 結束後讀回來。

    info = struct();
    info.triggered = triggered;
    info.triggerIteration = triggerIteration;
    info.lastRelativeImprovement = lastRelativeImprovement;
    info.numberOfAcceptedImprovements = numberOfAcceptedImprovements;

    setappdata(0, 'stage2EtaStopInfo', info);
end
