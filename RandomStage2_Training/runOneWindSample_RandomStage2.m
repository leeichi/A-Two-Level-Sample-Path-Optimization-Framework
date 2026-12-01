function results = runOneWindSample_RandomStage2( ...
    nWindSample, windSeed, layoutSeed, nRandomTurbine)
% runOneWindSample_RandomStage2
%
% Random fixed-N initialization + Stage 2 only
%
% 本程式不執行 Stage 1。
%
% ------------------------------------------------------------
% Experimental structure
% ------------------------------------------------------------
%
% Wind data:
%   determined by
%       nWindSample
%       windSeed
%
% Random initial layout:
%   determined by
%       layoutSeed
%
% Example:
%
%   nWindSample = 10
%   windSeed     = 5
%   layoutSeed   = 83
%
% means:
%
%   wind_direction_10_seed5.xlsx
%   wind_speed_10_seed5.xlsx
%
% combined with:
%
%   random_layout_N35_seed83.mat
%
% and then directly run Stage 2 patternsearch.
%
% ------------------------------------------------------------


    totalTimer = tic;


    %% ========================================================
    %% 1. Basic parameters
    %% ========================================================

    params.nWindSample = ...
        nWindSample;

    params.windSeed = ...
        windSeed;

    params.layoutSeed = ...
        layoutSeed;


    %% --------------------------------------------------------
    %% Terrain settings
    %% --------------------------------------------------------

    params.imageFile = ...
        'try.jpg';

    params.imageThreshold = ...
        0.2;

    params.candidateSpacingPixel = ...
        15;

    params.coordinateScale = ...
        10;


    %% --------------------------------------------------------
    %% Sorting method
    %% --------------------------------------------------------

    params.sortingMethod = ...
        'projection';


    %% --------------------------------------------------------
    %% Wake model
    %% --------------------------------------------------------

    params.wakeModelMethod = ...
        'partialOverlap';


    %% --------------------------------------------------------
    %% Stage 1 functions are NOT used
    %% --------------------------------------------------------

    params.useWakePrecompute = ...
        false;

    params.useLayoutCache = ...
        false;


    %% --------------------------------------------------------
    %% Stage 2 eta stopping rule
    %% --------------------------------------------------------

    params.useStage2EtaStop = ...
        false;

    params.stage2EtaTol = ...
        1e-5;


    %% ========================================================
    %% 2. Turbine / wake parameters
    %% ========================================================

    params.CT = ...
        0.88;

    params.hubHeight = ...
        60;

    params.roughness = ...
        0.3;

    params.rotorRadius = ...
        20;


    params.wakeDecay = ...
        0.5 / ...
        log( ...
        params.hubHeight ...
        / params.roughness);


    params.wakeStrengthFactor = ...
        1;


    %% --------------------------------------------------------
    %% Constraints
    %% --------------------------------------------------------

    params.minTurbineDistance = ...
        150;

    params.infeasiblePenalty = ...
        1e6;


    %% ========================================================
    %% 3. Power curve
    %% ========================================================

    params.cutInSpeed = ...
        6;

    params.ratedSpeed = ...
        12;

    params.cutOutSpeed = ...
        25;

    params.ratedPower = ...
        0.3 * ...
        params.ratedSpeed^3;


    %% --------------------------------------------------------
    %% Energy settings
    %% --------------------------------------------------------

    params.operatingPeriodDuration = ...
        1;

    params.operatingPeriodsPerYear = ...
        8760;


    %% ========================================================
    %% 4. Read wind data
    %% ========================================================

    fprintf('\n');
    fprintf('============================================\n');
    fprintf('Read wind data\n');
    fprintf('m          = %d\n', nWindSample);
    fprintf('wind seed  = %d\n', windSeed);
    fprintf('layout seed= %d\n', layoutSeed);
    fprintf('============================================\n');


    dataFolder = ...
        'wind_data';


    windDirectionFile = ...
        fullfile( ...
        dataFolder, ...
        sprintf( ...
        'wind_direction_%d_seed%d.xlsx', ...
        nWindSample, ...
        windSeed));


    windSpeedFile = ...
        fullfile( ...
        dataFolder, ...
        sprintf( ...
        'wind_speed_%d_seed%d.xlsx', ...
        nWindSample, ...
        windSeed));


    %% Check files

    if ~isfile(windDirectionFile)

        error( ...
            'Cannot find wind direction file: %s', ...
            windDirectionFile);

    end


    if ~isfile(windSpeedFile)

        error( ...
            'Cannot find wind speed file: %s', ...
            windSpeedFile);

    end


    %% Read Excel

    wdRaw = ...
        readcell(windDirectionFile);

    wsRaw = ...
        readcell(windSpeedFile);


    wd = ...
        cell2mat( ...
        wdRaw(2:5, 2:end));


    ws = ...
        cell2mat( ...
        wsRaw(2:5, 2:end));


    %% Check dimensions

    if ~isequal(size(wd), size(ws))

        error( ...
            'wd and ws sizes do not match: wd=%s, ws=%s', ...
            mat2str(size(wd)), ...
            mat2str(size(ws)));

    end


    if size(wd, 1) ~= 4

        error( ...
            'wd should have 4 rows. Current size = %s', ...
            mat2str(size(wd)));

    end


    if size(wd, 2) ~= nWindSample

        warning( ...
            ['Wind sample size differs from nWindSample: ' ...
             'read=%d, expected=%d'], ...
             size(wd, 2), ...
             nWindSample);

    end


    fprintf( ...
        'wd size = %d x %d\n', ...
        size(wd,1), ...
        size(wd,2));

    fprintf( ...
        'ws size = %d x %d\n', ...
        size(ws,1), ...
        size(ws,2));


    %% ========================================================
    %% 5. Load terrain
    %% ========================================================

    terrain = ...
        loadTerrain(params);


    fprintf( ...
        'Candidate locations = %d\n', ...
        size(terrain.candidateLocations,1));


    %% ========================================================
    %% 6. Load random initial layout
    %% ========================================================

    randomLayoutFolder = ...
        sprintf( ...
        'random_layouts_N%d', ...
        nRandomTurbine);


    randomLayoutFile = ...
        fullfile( ...
        randomLayoutFolder, ...
        sprintf( ...
        'random_layout_N%d_seed%d.mat', ...
        nRandomTurbine, ...
        layoutSeed));


    if ~isfile(randomLayoutFile)

        error( ...
            'Cannot find random layout file: %s', ...
            randomLayoutFile);

    end


    randomData = ...
        load( ...
        randomLayoutFile, ...
        'initialCoordinates');


    if ~isfield( ...
            randomData, ...
            'initialCoordinates')

        error( ...
            ['Variable initialCoordinates does not exist in ' ...
             'random layout file: %s'], ...
             randomLayoutFile);

    end


    initialCoordinates = ...
        randomData.initialCoordinates;


    %% ========================================================
    %% 6.1 Check random layout dimensions
    %% ========================================================

    if size(initialCoordinates, 2) ~= 2

        error( ...
            'initialCoordinates must be N x 2. Current size = %s', ...
            mat2str(size(initialCoordinates)));

    end


    if size(initialCoordinates, 1) ~= nRandomTurbine

        error( ...
            ['Number of turbines does not match. ' ...
             'Expected=%d, actual=%d'], ...
             nRandomTurbine, ...
             size(initialCoordinates,1));

    end


    fprintf('\n');
    fprintf('Random initial layout loaded\n');
    fprintf('layout seed = %d\n', ...
        layoutSeed);

    fprintf('Number of turbines = %d\n', ...
        size(initialCoordinates,1));


    %% ========================================================
    %% 6.2 Initial minimum distance
    %% ========================================================

    pairwiseDistance = ...
        pdist(initialCoordinates);


    initialMinimumDistance = ...
        min(pairwiseDistance);


    fprintf( ...
        'Initial minimum distance = %.4f\n', ...
        initialMinimumDistance);


    if initialMinimumDistance < ...
            params.minTurbineDistance

        error( ...
            ['Initial layout violates minimum distance: ' ...
             '%.4f < %.4f'], ...
             initialMinimumDistance, ...
             params.minTurbineDistance);

    end


    %% ========================================================
    %% 7. Evaluate random initial layout
    %% ========================================================

    fprintf('\n');
    fprintf('============================================\n');
    fprintf('Initial Random Layout\n');
    fprintf('============================================\n');


    [OF_initial, detailsInitial] = ...
        evaluateWindFarmContinuous( ...
        initialCoordinates, ...
        wd, ...
        ws, ...
        terrain, ...
        params);


    fprintf( ...
        'Initial CEEP          = %.12e\n', ...
        detailsInitial.CEEP);

    fprintf( ...
        'Initial annual energy = %.6f\n', ...
        detailsInitial.annualEnergy);

    fprintf( ...
        'Initial cost          = %.6f\n', ...
        detailsInitial.cost);


    %% ========================================================
    %% 8. Stage 2 continuous optimization
    %% ========================================================

    fprintf('\n');
    fprintf('============================================\n');
    fprintf('Start Stage 2 patternsearch\n');
    fprintf('============================================\n');


    stage2Timer = ...
        tic;


    [xBestContinuous, ...
     fBestContinuous, ...
     output] = ...
        optimizeContinuousLayout( ...
        initialCoordinates, ...
        wd, ...
        ws, ...
        terrain, ...
        params);


    stage2Time = ...
        toc(stage2Timer);


    fprintf('\n');
    fprintf( ...
        'Stage 2 time = %.2f seconds = %.2f minutes\n', ...
        stage2Time, ...
        stage2Time/60);


    fprintf( ...
        'Stage 2 objective = %.12e\n', ...
        fBestContinuous);


    %% ========================================================
    %% 9. Evaluate final Stage 2 layout
    %% ========================================================

    [OF_level2, detailsLevel2] = ...
        evaluateWindFarmContinuous( ...
        xBestContinuous, ...
        wd, ...
        ws, ...
        terrain, ...
        params);


    %% ========================================================
    %% 10. Check turbine number
    %% ========================================================

    if detailsLevel2.nTurbine ~= ...
            nRandomTurbine

        warning( ...
            ['Unexpected turbine number after Stage 2: ' ...
             'expected=%d, actual=%d'], ...
             nRandomTurbine, ...
             detailsLevel2.nTurbine);

    end


    %% ========================================================
    %% 11. Final minimum distance
    %% ========================================================

    finalPairwiseDistance = ...
        pdist(xBestContinuous);


    finalMinimumDistance = ...
        min(finalPairwiseDistance);


    fprintf( ...
        'Final minimum distance = %.4f\n', ...
        finalMinimumDistance);


    if finalMinimumDistance < ...
            params.minTurbineDistance

        warning( ...
            ['Stage 2 final layout minimum distance is below %.2f. ' ...
             'Current value = %.4f'], ...
             params.minTurbineDistance, ...
             finalMinimumDistance);

    end


    %% ========================================================
    %% 12. Calculate improvement
    %% ========================================================

    CEEPImprovement = ...
        detailsInitial.CEEP ...
        - detailsLevel2.CEEP;


    if detailsInitial.CEEP ~= 0

        CEEPImprovementPercent = ...
            100 ...
            * CEEPImprovement ...
            / detailsInitial.CEEP;

    else

        CEEPImprovementPercent = ...
            NaN;

    end


    %% ========================================================
    %% 13. Prepare terrain for saving
    %% ========================================================

    terrainForResults = ...
        terrain;


    if isfield( ...
            terrainForResults, ...
            'wakeTable')

        terrainForResults = ...
            rmfield( ...
            terrainForResults, ...
            'wakeTable');

    end


    %% ========================================================
    %% 14. Total time
    %% ========================================================

    totalTime = ...
        toc(totalTimer);


    %% ========================================================
    %% 15. Results structure
    %% ========================================================

    results = struct();


    %% --------------------------------------------------------
    %% Method
    %% --------------------------------------------------------

    results.method = ...
        'RandomStage2Only';


    %% --------------------------------------------------------
    %% Experimental IDs
    %% --------------------------------------------------------

    results.nWindSample = ...
        nWindSample;

    results.windSeed = ...
        windSeed;

    results.layoutSeed = ...
        layoutSeed;

    results.nRandomTurbine = ...
        nRandomTurbine;


    %% --------------------------------------------------------
    %% Files
    %% --------------------------------------------------------

    results.windDirectionFile = ...
        windDirectionFile;

    results.windSpeedFile = ...
        windSpeedFile;

    results.randomLayoutFile = ...
        randomLayoutFile;


    %% --------------------------------------------------------
    %% Parameters / data
    %% --------------------------------------------------------

    results.params = ...
        params;

    results.wd = ...
        wd;

    results.ws = ...
        ws;

    results.terrain = ...
        terrainForResults;


    %% --------------------------------------------------------
    %% Coordinates
    %% --------------------------------------------------------

    results.initialCoordinates = ...
        initialCoordinates;

    results.xBestContinuous = ...
        xBestContinuous;


    %% --------------------------------------------------------
    %% Objectives
    %% --------------------------------------------------------

    results.OF_initial = ...
        OF_initial;

    results.OF_level2 = ...
        OF_level2;

    results.fBestContinuous = ...
        fBestContinuous;


    %% --------------------------------------------------------
    %% Details
    %% --------------------------------------------------------

    results.detailsInitial = ...
        detailsInitial;

    results.detailsLevel2 = ...
        detailsLevel2;


    %% --------------------------------------------------------
    %% Minimum distance
    %% --------------------------------------------------------

    results.initialMinimumDistance = ...
        initialMinimumDistance;

    results.finalMinimumDistance = ...
        finalMinimumDistance;


    %% --------------------------------------------------------
    %% Improvement
    %% --------------------------------------------------------

    results.CEEPImprovement = ...
        CEEPImprovement;

    results.CEEPImprovementPercent = ...
        CEEPImprovementPercent;


    %% --------------------------------------------------------
    %% Patternsearch output
    %% --------------------------------------------------------

    results.output = ...
        output;


    %% --------------------------------------------------------
    %% Timing
    %% --------------------------------------------------------

    results.timing.totalTimeSeconds = ...
        totalTime;

    results.timing.totalTimeMinutes = ...
        totalTime / 60;

    results.timing.stage2TimeSeconds = ...
        stage2Time;

    results.timing.stage2TimeMinutes = ...
        stage2Time / 60;


    %% ========================================================
    %% 16. Print summary
    %% ========================================================

    fprintf('\n');
    fprintf('============================================================\n');
    fprintf('Random Stage 2 Optimization Summary\n');
    fprintf('============================================================\n');

    fprintf( ...
        'm           : %d\n', ...
        nWindSample);

    fprintf( ...
        'Wind seed   : %d\n', ...
        windSeed);

    fprintf( ...
        'Layout seed : %d\n', ...
        layoutSeed);


    fprintf('\n');

    fprintf('%-28s %16s %16s\n', ...
        'Metric', ...
        'Initial', ...
        'Stage 2');


    fprintf('%-28s %16d %16d\n', ...
        'Number of turbines', ...
        detailsInitial.nTurbine, ...
        detailsLevel2.nTurbine);


    fprintf('%-28s %16.6f %16.6f\n', ...
        'Annual energy', ...
        detailsInitial.annualEnergy, ...
        detailsLevel2.annualEnergy);


    fprintf('%-28s %16.12e %16.12e\n', ...
        'CEEP', ...
        detailsInitial.CEEP, ...
        detailsLevel2.CEEP);


    fprintf('%-28s %16.6f %16.6f\n', ...
        'Cost', ...
        detailsInitial.cost, ...
        detailsLevel2.cost);


    fprintf('%-28s %16.4f %16.4f\n', ...
        'Minimum distance', ...
        initialMinimumDistance, ...
        finalMinimumDistance);


    fprintf('------------------------------------------------------------\n');

    fprintf( ...
        'CEEP improvement         = %.12e\n', ...
        CEEPImprovement);

    fprintf( ...
        'CEEP improvement percent = %.6f %%\n', ...
        CEEPImprovementPercent);


    fprintf('------------------------------------------------------------\n');

    fprintf( ...
        'Stage 2 time = %.2f sec = %.2f min\n', ...
        stage2Time, ...
        stage2Time/60);

    fprintf( ...
        'Total time   = %.2f sec = %.2f min\n', ...
        totalTime, ...
        totalTime/60);

    fprintf('============================================================\n');


end