function world = generateOcean(region, month, cfg, varargin)
% GENERATEOCEAN Nominal regional matrices on a fictional planning grid; no observations or random values.
if ischar(region) && strcmp(region,'config'), world=configuration(); return; end
if ischar(region) && strcmp(region,'distance')
    world=coast_distance(month,cfg,varargin{1}); return;
end
if nargin<3, cfg=configuration(); end
validateattributes(region,{'numeric'},{'scalar','integer','>=',1,'<=',7});
validateattributes(month,{'numeric'},{'scalar','integer','>=',1,'<=',12});
world=island_geometry(cfg); world.region=region; world.month=month;
world.regionName=cfg.regionNames{region};
world.dataLabel='Academic simulation - nominal engineering assumptions';
X=world.X; Y=world.Y; coast=inf(size(X));
world.islandDistance=cell(1,5);
for i=1:5
    dist=coast_distance(X,Y,world.islands(i).poly);
    world.islandDistance{i}=dist; coast=min(coast,dist);
end
world.coastDistance=coast;
p=cfg.nominal(region,:);
% Smooth deterministic seasonal cycle; Southern Ocean reverses the phase.
phase=7; if region==4, phase=1; end
f=1+p(7)*cos(2*pi*((1:12)-phase)/12);
f=f/sum(f.*cfg.monthDays)*sum(cfg.monthDays);
spatial=1+.045*sin(X/13).*cos(Y/19)-.02*exp(-coast/5);
world.annualIrradiance=p(1)*spatial;
world.monthlyFactors=f;
world.irradiance=world.annualIrradiance*f(month);
world.depth=max(4,12+p(4)*coast+8*sin(X/18).*cos(Y/23));
seasonStorm=1+.25*sin(2*pi*(month-8)/12);
world.wave=max(.1,p(2)*(.70+.32*sin(X/19).^2+.22*cos(Y/17).^2)*seasonStorm);
world.storm=min(1,max(0,p(3)+.32*exp(-((X-72).^2+(Y-60).^2)/300) ...
    +.12*sin(X/21).*cos(Y/18)+.08*sin(2*pi*(month-8)/12)));
world.ecology=min(1,max(0,p(5)+.32*exp(-coast/4) ...
    +.25*exp(-((X-60).^2+(Y-35).^2)/120)));
world.pollution=min(1,max(0,p(6)+.28*exp(-((X-35).^2+(Y-65).^2)/220) ...
    +.08*sin(X/16).*sin(Y/20)));
% Consistent replacement interface: six matrices, solar supplied as twelve monthly slices.
world.monthlyIrradiance=world.annualIrradiance.*reshape(f,1,1,12);
if ~isempty(varargin)
    data=varargin{1}; names={'irradiance','wave','storm','depth','ecology','pollution'};
    assert(all(isfield(data,names)),'Replacement data needs all six environmental fields.');
    assert(isequal(size(data.irradiance),[world.ny world.nx 12]),'Solar data must have twelve monthly slices.');
    assert(isreal(data.irradiance)&&all(data.irradiance(isfinite(data.irradiance))>=0)&&~any(isinf(data.irradiance(:))),'Invalid solar values.');
    world.monthlyIrradiance=data.irradiance;
    for j=2:6
        A=data.(names{j}); assert(isreal(A)&&~any(isinf(A(:)))&&all(A(isfinite(A))>=0),'Matrices require nonnegative finite values or NaN.'); assert(isequal(size(A),size(X)),'Environmental matrices must match the grid.');
        if any(strcmp(names{j},{'storm','ecology','pollution'})), assert(all(A(isfinite(A))<=1),'Risk and sensitivity indices must be within [0,1].'); end
        world.(names{j})=A;
    end
    world.irradiance=data.irradiance(:,:,month);
    world.annualIrradiance=sum(data.irradiance.*reshape(cfg.monthDays,1,1,12),3)/sum(cfg.monthDays);
end
% Designated synthetic sanctuaries and very sensitive coastal habitat are hard exclusions.
world.protected=world.waterMask & (world.ecology>=cfg.limits.ecoThreshold | ...
    ((X-63).^2/7^2+(Y-42).^2/5^2<=1));
if ~isempty(varargin) && isfield(data,'protected')
    assert(isequal(size(data.protected),size(X)),'Protection mask must match the grid.');
    assert(islogical(data.protected)||all(ismember(data.protected(:),[0 1])),'Protection mask must contain logical or binary values.');
    world.protected=world.waterMask & (logical(data.protected)|world.ecology>=cfg.limits.ecoThreshold);
end
world.monthDays=cfg.monthDays;
fields={'irradiance','annualIrradiance','depth','wave','storm','ecology','pollution'};
for k=1:numel(fields)
    A=world.(fields{k}); A(~world.waterMask)=NaN; world.(fields{k})=A;
end
end

function world = island_geometry(cfg)
% Existing Fourier/affine geometry on the configured 100 x 100 km grid.

world.dx       = cfg.domain.dx;
world.dy       = cfg.domain.dy;
world.nx       = cfg.domain.nx;
world.ny       = cfg.domain.ny;
world.cellArea = cfg.domain.cellArea;
world.x        = cfg.domain.x;
world.y        = cfg.domain.y;
[world.X, world.Y] = meshgrid(world.x, world.y);

theta = linspace(0, 2*pi, cfg.numBoundaryPoints)';
theta(end) = theta(1);

numIsl = numel(cfg.islands);
landMask = false(world.ny, world.nx);
islandIDGrid = zeros(world.ny, world.nx);

for i = 1:numIsl
    ic = cfg.islands(i);
    % Radial Fourier perturbation in local coordinates
    pert = zeros(size(theta));
    for m = 1:numel(ic.k)
        pert = pert + ic.a(m)*cos(ic.k(m)*theta) + ic.b(m)*sin(ic.k(m)*theta);
    end
    r = ic.baseRadius * (1 + pert);
    localPts = [r .* cos(theta), r .* sin(theta)];

    % 2D homogeneous affine transformation matrix T (Scale -> Rotate -> Reflect -> Translate)
    ang = deg2rad(ic.rotDeg);
    R = [cos(ang), -sin(ang); sin(ang), cos(ang)];
    S = diag(ic.scale);
    M = eye(2);
    if ic.reflect, M(2,2) = -1; end
    T = [M * R * S, ic.center(:); 0, 0, 1];

    homo = T * [localPts'; ones(1, numel(theta))];
    poly = homo(1:2, :)';

    % Shoelace / Green's theorem polygon area and centroid
    N = size(poly, 1) - 1;
    crossP = poly(1:N,1).*poly(2:N+1,2) - poly(2:N+1,1).*poly(1:N,2);
    areaSigned = 0.5 * sum(crossP);
    cx = sum((poly(1:N,1) + poly(2:N+1,1)) .* crossP) / (6 * areaSigned);
    cy = sum((poly(1:N,2) + poly(2:N+1,2)) .* crossP) / (6 * areaSigned);

    % Rasterize the polygon onto the configured grid.
    in = inpolygon(world.X, world.Y, poly(:,1), poly(:,2));
    landMask = landMask | in;
    islandIDGrid(in) = i;

    islands(i) = struct('id', ic.id, 'name', ic.name, 'center', ic.center, ...
        'centroid', [cx, cy], 'areaKm2', abs(areaSigned), 'poly', poly, 'mask', in, 'capacityMW',ic.capacityMW); %#ok<AGROW>
end

world.islands      = islands;
world.landMask     = landMask;
world.waterMask    = ~landMask;
world.islandIDGrid = islandIDGrid;
end

function distance = coast_distance(X, Y, poly)
% COASTLINE_DISTANCE Exact Euclidean distance to closed polygon segments (km).
validateattributes(poly, {'numeric'}, {'2d','ncols',2,'finite'});
if ~isequal(poly(1,:), poly(end,:)), poly(end+1,:) = poly(1,:); end
distanceSquared = inf(size(X));
for k = 1:size(poly,1)-1
    a = poly(k,:); v = poly(k+1,:) - a;
    lengthSquared = sum(v.^2);
    if lengthSquared == 0, continue; end
    t = min(1, max(0, ((X-a(1))*v(1) + (Y-a(2))*v(2))/lengthSquared));
    distanceSquared = min(distanceSquared, (X-a(1)-t*v(1)).^2 + (Y-a(2)-t*v(2)).^2);
end
distance = sqrt(distanceSquared);
end

function cfg = configuration()
% CONFIG - All nominal data, geometry and engineering assumptions in one structure.

%% 1. Spatial Grid (100 km x 100 km at 0.4 km resolution)
cfg.domain.widthKm    = 100.0;
cfg.domain.heightKm   = 100.0;
cfg.domain.dx         = 0.4;
cfg.domain.dy         = 0.4;
cfg.domain.nx         = round(cfg.domain.widthKm / cfg.domain.dx);
cfg.domain.ny         = round(cfg.domain.heightKm / cfg.domain.dy);
cfg.domain.cellArea   = cfg.domain.dx * cfg.domain.dy; % 0.16 km^2
cfg.domain.x          = ((1:cfg.domain.nx)-0.5)*cfg.domain.dx;
cfg.domain.y          = ((1:cfg.domain.ny)-0.5)*cfg.domain.dy;

%% 2. Five Fictional Islands (Fourier-Perturbed Shapes)
cfg.numBoundaryPoints = 200;
cfg.islands = [
    struct('id','A','name','Island A','center',[25,75],'baseRadius',7.0, ...
           'k',[2,3,4],'a',[0.18,0.00,0.08],'b',[0.00,-0.12,0.00],'scale',[1.15,0.90],'rotDeg',35,'reflect',false), ...
    struct('id','B','name','Island B','center',[76,78],'baseRadius',5.2, ...
           'k',[2,3,5],'a',[0.00,0.22,0.00],'b',[0.15,0.00,-0.09],'scale',[1.30,0.85],'rotDeg',-45,'reflect',false), ...
    struct('id','C','name','Island C','center',[50,48],'baseRadius',8.8, ...
           'k',[2,3,4,5],'a',[-0.20,0.14,0.00,-0.06],'b',[0.00,0.00,0.10,0.00],'scale',[1.05,1.10],'rotDeg',70,'reflect',false), ...
    struct('id','D','name','Island D','center',[22,25],'baseRadius',5.8, ...
           'k',[2,3,4],'a',[0.25,0.00,-0.10],'b',[0.00,0.18,0.00],'scale',[1.25,0.80],'rotDeg',120,'reflect',true), ...
    struct('id','E','name','Island E','center',[78,28],'baseRadius',7.5, ...
           'k',[2,3,4],'a',[0.00,-0.18,0.00],'b',[0.20,0.00,-0.12],'scale',[0.95,1.20],'rotDeg',-25,'reflect',false)
];

%% Illustrative engineering limits, not certified design limits.
cfg.solar = struct('efficiency',0.20,'performanceRatio',0.80,'footprintFactor',1.60);
cfg.limits = struct('minDepth',10,'maxDepth',120,'maxWave',2.5, ...
    'maxStorm',0.70,'ecoThreshold',0.82,'coastalBuffer',1.5,'maxCable',25);
% Benefits: irradiance, calm waves, low storm risk, depth window, low ecology, clean water.
cfg.weights = [0.30 0.15 0.20 0.10 0.20 0.05];
% Search each viable component from spatially distributed peaks, not only its best cell.
cfg.search = struct('tiles',5,'peaksPerComponent',12);
% Synthetic island integration limits (MWp), unrelated to real infrastructure.
capacity = [1500 1000 2500 800 1800];
for i=1:5, cfg.islands(i).capacityMW = capacity(i); end
cfg.regionNames = {'Pacific Ocean','Atlantic Ocean','Indian Ocean','Southern Ocean', ...
    'Arctic Ocean','Mediterranean Sea','Caribbean Sea'};
% Rows: daily G, Hs, storm baseline, shelf slope, ecology, pollution, seasonal amplitude.
cfg.nominal = [5.2 1.6 .35 3.0 .48 .20 .18; ...
    4.4 1.9 .32 3.8 .43 .28 .28; ...
    5.7 1.5 .45 2.8 .55 .30 .22; ...
    3.2 2.8 .55 7.0 .38 .10 .55; ...
    2.5 1.4 .18 3.2 .62 .12 .85; ...
    5.0 1.1 .12 4.2 .52 .38 .32; ...
    5.6 1.3 .52 2.0 .65 .25 .12];
cfg.monthDays = [31 28 31 30 31 30 31 31 30 31 30 31];
cfg.defaultPower = 500;
cfg.rootDir = fileparts(mfilename('fullpath'));
end
