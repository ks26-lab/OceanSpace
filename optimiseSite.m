function site = optimiseSite(world, assessment, island, requestedMW, cfg, keepGoing)
% OPTIMISESITE Compare complete connected footprints from distributed local peaks.
% Exact global certification is reported only when the unconstrained bound is attained.
if ischar(world) && strcmp(world,'simulate')
    site=energyResult(assessment,island,requestedMW,cfg); return;
end
if nargin<6, keepGoing=@() true; end
validateattributes(requestedMW,{'numeric'},{'real','scalar','finite','positive'});
site=struct('feasible',false,'reason','','mask',false(size(world.X)), ...
    'indices',[],'occupancy',[],'requestedMW',requestedMW,'availableMW',0, ...
    'candidates',struct([]),'selectedID',0,'upperBound',NaN,'optimalityGap',NaN, ...
    'certified',false,'componentAreaKm2',0);
site.targetIsland=island;
if requestedMW>world.islands(island).capacityMW
    site.reason=sprintf('Request exceeds %s integration limit of %.0f MWp.', ...
        world.islands(island).name,world.islands(island).capacityMW); return;
end
perCell=world.cellArea*1000*cfg.solar.efficiency/cfg.solar.footprintFactor;
cellEquivalent=requestedMW/perCell;
K=max(1,ceil(cellEquivalent-1e-12)); fraction=min(1,cellEquivalent-(K-1));
S=assessment.score; eligible=assessment.eligible & isfinite(S); remaining=eligible;
allIdx=find(eligible); [~,order]=sort(S(allIdx),'descend'); ranked=allIdx(order);
if numel(ranked)>=K
    site.upperBound=(sum(S(ranked(1:K-1)))+fraction*S(ranked(K)))/cellEquivalent;
end
queue=zeros(nnz(eligible),1); largest=0; visits=0; componentID=0;
records=struct([]); keys={}; best=-Inf; bestDistance=Inf; bestIndex=0;
for seed=ranked(:)'
    if ~remaining(seed), continue; end
    head=1; tail=1; queue(1)=seed; remaining(seed)=false;
    while head<=tail
        current=queue(head); head=head+1;
        near=adjacent(current,size(S)); near=near(remaining(near));
        remaining(near)=false; queue(tail+(1:numel(near)))=near; tail=tail+numel(near);
        visits=visits+1;
        if mod(visits,1000)==0 && ~keepGoing(), site.reason='Simulation reset.'; return; end
    end
    largest=max(largest,tail); componentID=componentID+1;
    if tail<K, continue; end
    members=queue(1:tail); allowed=false(size(S)); allowed(members)=true;
    % Cover distinct high-quality clusters and the whole component spatially.
    seeds=searchSeeds(members,allowed,S,cfg.search);
    for start=seeds(:)'
        indices=grow(allowed,S,start,K);
        key=sprintf('%d,',sort(indices));
        if any(strcmp(keys,key)), continue; end
        keys{end+1}=key; %#ok<AGROW>
        occupancy=ones(K,1); [~,lowest]=min(S(indices)); occupancy(lowest)=fraction;
        quality=sum(S(indices).*occupancy)/cellEquivalent;
        distance=sum(world.islandDistance{island}(indices).*occupancy)/cellEquivalent;
        j=numel(records)+1;
        records(j).id=j; records(j).component=componentID; records(j).seed=start;
        records(j).indices=indices; records(j).occupancy=occupancy; records(j).score=quality;
        records(j).componentAreaKm2=tail*world.cellArea;
        records(j).capacityMW=requestedMW; records(j).meanCoastDistanceKm=distance;
        prefer=quality>best+1e-12 || (abs(quality-best)<=1e-12 && distance<bestDistance);
        if prefer
            best=quality; bestDistance=distance; bestIndex=j;
        end
        if ~keepGoing(), site.reason='Simulation reset.'; return; end
    end
end
site.availableMW=min(largest*perCell,world.islands(island).capacityMW);
site.candidates=records;
if isempty(records)
    site.reason=sprintf('Largest connected eligible area supports %.1f MWp; %.1f MWp requested.',site.availableMW,requestedMW);
    return;
end
chosen=records(bestIndex); site.feasible=true; site.selectedID=bestIndex;
site.indices=chosen.indices; site.occupancy=chosen.occupancy; site.mask(site.indices)=true;
site.componentAreaKm2=chosen.componentAreaKm2;
site.optimalityGap=max(0,site.upperBound-chosen.score);
site.certified=site.optimalityGap<1e-10;
site.reason=sprintf('Highest occupancy-weighted score among %d distinct connected footprints; shorter coast distance breaks ties.',numel(records));
end

function seeds=searchSeeds(members,allowed,S,search)
A=S; A(~allowed)=-Inf;
neighbor=max(cat(3,[-Inf(1,size(A,2));A(1:end-1,:)], ...
    [A(2:end,:);-Inf(1,size(A,2))],[-Inf(size(A,1),1),A(:,1:end-1)], ...
    [A(:,2:end),-Inf(size(A,1),1)]),[],3);
peaks=find(allowed & A>=neighbor);
[~,order]=sort(A(peaks),'descend'); count=min(search.peaksPerComponent,numel(order));
seeds=peaks(order(1:count));
[r,c]=ind2sub(size(S),members);
tile=floor((r-1)/size(S,1)*search.tiles)+search.tiles*floor((c-1)/size(S,2)*search.tiles);
for t=unique(tile(:))'
    local=members(tile==t); [~,best]=max(S(local)); seeds(end+1)=local(best); %#ok<AGROW>
end
seeds=unique(seeds,'stable');
end

function indices=grow(allowed,S,seed,K)
% Incremental frontier avoids rebuilding/scanning the entire grid for every cell.
indices=zeros(K,1); selected=false(size(S)); queued=false(size(S));
pool=seed; queued(seed)=true;
for k=1:K
    [~,best]=max(S(pool)); current=pool(best); pool(best)=[];
    indices(k)=current; selected(current)=true;
    near=adjacent(current,size(S)); near=near(allowed(near)&~selected(near)&~queued(near));
    pool=[pool(:);near(:)]; queued(near)=true;
end
end

function idx=adjacent(current,dims)
[r,c]=ind2sub(dims,current); idx=[];
if r>1, idx(end+1)=current-1; end
if r<dims(1), idx(end+1)=current+1; end
if c>1, idx(end+1)=current-dims(1); end
if c<dims(2), idx(end+1)=current+dims(1); end
end

function result = energyResult(world, assessment, site, cfg)
% SIMULATEDEPLOYMENT Spatial and monthly temporal energy quadrature.
result=struct('feasible',site.feasible,'reason',site.reason,'capacityMW',0, ...
    'annualEnergyMWh',0,'areaKm2',0,'suitability',NaN,'monthlyEnergyMWh',zeros(1,12), ...
    'excludedPercent',assessment.excludedPercent,'availableMW',site.availableMW);
result.componentAreaKm2=site.componentAreaKm2;
result.candidateCount=numel(site.candidates); result.siteID=site.selectedID;
result.selectionReason=site.reason; result.certified=site.certified;
result.optimalityGap=site.optimalityGap;
if ~site.feasible, return; end
idx=site.indices; occ=site.occupancy;
cellCapacity=world.cellArea*1000*cfg.solar.efficiency/cfg.solar.footprintFactor;
capacity=cellCapacity*occ;
result.capacityMW=sum(capacity);
result.areaKm2=sum(occ)*world.cellArea;
result.suitability=sum(assessment.score(idx).*occ)/sum(occ);
result.centroid=[sum(world.X(idx).*occ),sum(world.Y(idx).*occ)]/sum(occ);
% 1 MWp * 1 kWh/m2/day / (1 kW/m2 STC) = 1 MWh/day.
if isfield(world,'monthlyIrradiance')
    for m=1:12
        G=world.monthlyIrradiance(:,:,m);
        result.monthlyEnergyMWh(m)=sum(capacity.*G(idx))*cfg.solar.performanceRatio*world.monthDays(m);
    end
else
    baseDailyEnergy=sum(capacity.*world.annualIrradiance(idx))*cfg.solar.performanceRatio;
    result.monthlyEnergyMWh=baseDailyEnergy*world.monthlyFactors.*cfg.monthDays;
end
result.annualEnergyMWh=sum(result.monthlyEnergyMWh);
result.meanIrradiance=sum(world.irradiance(idx).*occ)/sum(occ);
fields={'wave','storm','depth','ecology','pollution'};
for k=1:numel(fields)
    A=world.(fields{k}); result.(fields{k})=sum(A(idx).*occ)/sum(occ);
end
% Straight centroid-to-coast screening distance, not an engineered cable route.
poly=world.islands(site.targetIsland).poly;
point=result.centroid; best=Inf; coastPoint=[NaN NaN];
for k=1:size(poly,1)-1
    a=poly(k,:); v=poly(k+1,:)-a;
    if sum(v.^2)==0, continue; end
    t=min(1,max(0,dot(point-a,v)/sum(v.^2))); near=a+t*v;
    if norm(point-near)<best, best=norm(point-near); coastPoint=near; end
end
result.distanceKm=best; result.coastPoint=coastPoint;
end
