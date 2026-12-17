function testOceanSpace(testUI)
% Numerical tests use only nominal matrices; nothing is fetched or imported.
if nargin<1, testUI=true; end
cfg=generateOcean('config'); count=0;
for r=1:7
    w=generateOcean(r,7,cfg); repeat=generateOcean(r,7,cfg);
    assert(isequaln(w.irradiance,repeat.irradiance),'Nominal data must be repeatable');
    assert(numel(w.islands)==5 && abs(sum(w.monthlyFactors.*cfg.monthDays)-365)<1e-10);
    for i=1:5
        a=calculateSuitability(w,i,cfg);
        assert(all(a.score(w.waterMask)>=0&a.score(w.waterMask)<=1));
        assert(~any(a.eligible(w.protected)));
        for capacity=[100 400 500]
            s=optimiseSite(w,a,i,capacity,cfg); q=optimiseSite('simulate',w,a,s,cfg);
            if s.feasible
                assert(all(a.eligible(s.indices)) && ~any(w.protected(s.indices)));
                assert(abs(q.capacityMW-capacity)<1e-9);
                assert(abs(q.areaKm2-capacity/(1000*.2/1.6))<1e-10);
                assert(abs(q.suitability-max([s.candidates.score]))<1e-10);
                expected=capacity*sum(w.annualIrradiance(s.indices).*s.occupancy)/sum(s.occupancy)*.8*365;
                assert(abs(q.annualEnergyMWh-expected)<1e-6);
                reached=false(size(s.mask)); reached(s.indices(1))=true;
                while true
                    next=s.mask&conv2(double(reached),[0 1 0;1 1 1;0 1 0],'same')>0;
                    if isequal(next,reached), break; end
                    reached=next;
                end
                assert(isequal(reached,s.mask),'Selected footprint must be contiguous');
            end
            count=count+1;
        end
    end
    fprintf('PASS region %d: five islands, three capacities.\n',r);
end
% Hand-check units, replaceability and masked derivatives independently.
w=generateOcean(1,7,cfg); data=struct();
for name={'wave','storm','depth','ecology','pollution'}, data.(name{1})=w.(name{1}); end
data.irradiance=5*ones(w.ny,w.nx,12); data.protected=w.protected;
v=generateOcean(1,7,cfg,data); a=calculateSuitability(v,3,cfg); s=optimiseSite(v,a,3,110,cfg);
assert(s.feasible); q=optimiseSite('simulate',v,a,s,cfg);
assert(abs(q.annualEnergyMWh-110*5*.8*365)<1e-6);
v.irradiance=2*v.X+3*v.Y; a=calculateSuitability(v,3,cfg);
assert(max(abs(a.irradianceGradient(:)-sqrt(13)))<1e-10);
assert(abs(a.integratedResourceGWhDay-sum(v.irradiance(a.assessedMask))*v.cellArea)<1e-8);
a.eligible(:)=false; assert(~optimiseSite(v,a,3,1,cfg).feasible);
for invalid={0,-1,Inf,NaN,1+1i}
    rejected=false;
    try
        optimiseSite(w,a,3,invalid{1},cfg);
    catch
        rejected=true;
    end
    assert(rejected);
end
testCandidateRanking(cfg);
testConstraints(cfg);
fprintf('PASS %d capacity scenarios, units, gradients, replacement matrices and independent ranking.\n',count);
if ~testUI, return; end
f=OceanSpace('Visible','off','FramePeriod',.03); cleanup=onCleanup(@() close(f)); u=f.UserData;
assert(numel(u.controls.region.String)==7&&numel(u.controls.island.String)==5&&numel(u.controls.month.String)==12);
for r=1:7, u.controls.region.Value=r; u.controls.region.Callback([],[]); end
u.controls.region.Value=1; u.controls.region.Callback([],[]);
for i=1:5
    u.controls.island.Value=i; u.controls.island.Callback([],[]);
    u.controls.power.String='10000'; u.start(); state=u.state(); assert(~state.busy&&isempty(state.result));
end

u.controls.island.Value=3; u.controls.power.String='500';
for m=1:12, u.controls.month.Value=m; u.controls.month.Callback([],[]); end
u.controls.month.Value=7; u.start(); u.pause(); state=u.state(); frame=state.frame;
pause(.2); state=u.state(); assert(state.paused&&state.frame==frame); u.pause();
started=tic;
while true
    state=u.state(); if ~state.busy, break; end
    assert(toc(started)<120,'Animation timeout'); pause(.05); drawnow;
end
assert(state.result.feasible&&isequal(state.stages,1:8),state.status);
for label={'START SIMULATION','PAUSE','RESET','FIT WORLD','INSPECT SITE'}
    assert(isscalar(findobj(f,'Style','pushbutton','String',label{1})));
end
before=state.result;
for view=1:7, u.layerView.Value=view; u.layerView.Callback([],[]); end
u.layerView.Value=1; u.layerView.Callback([],[]);
state=u.state(); assert(isequaln(before,state.result));
button=findobj(f,'String','INSPECT SITE'); button.Callback([],[]); assert(diff(xlim(u.axes))<100);
button=findobj(f,'String','FIT WORLD'); button.Callback([],[]); assert(abs(diff(xlim(u.axes))-100)<1e-8);
f.Visible='on'; drawnow; picture=getframe(f);
folder=fullfile(cfg.rootDir,'outputs'); if ~isfolder(folder), mkdir(folder); end
imwrite(picture.cdata,fullfile(folder,'nominal_application.png'));
u.reset(); state=u.state(); assert(isempty(state.world)&&isempty(state.result)&&state.frame==0);
u.start(); pause(.1); u.reset(); pause(.1); state=u.state(); assert(~state.busy&&state.frame==0);
assert(strcmp(u.timer.Running,'off'));
fprintf('PASS GUI selections, eight stages, map views, validation, pause/resume/reset.\n');
end

function testConstraints(cfg)
% Independent boundary cases: equality is allowed except the protection threshold.
onesGrid=ones(5); w=struct('waterMask',true(5),'irradiance',5*onesGrid, ...
    'wave',onesGrid,'storm',.2*onesGrid,'depth',45*onesGrid,'ecology',.2*onesGrid, ...
    'pollution',.1*onesGrid,'protected',false(5),'coastDistance',10*onesGrid, ...
    'islandDistance',{{10*onesGrid}},'monthlyIrradiance',5*ones(5,5,12),'dx',1,'dy',1,'cellArea',1);
fields={'depth','depth','wave','storm','coastDistance'};
edges=[cfg.limits.minDepth cfg.limits.maxDepth cfg.limits.maxWave cfg.limits.maxStorm cfg.limits.coastalBuffer];
directions=[-1 1 1 1 -1];
for k=1:numel(fields)
    v=w; v.(fields{k})(3,3)=edges(k); a=calculateSuitability(v,1,cfg);
    assert(a.eligible(3,3),'An allowed constraint boundary was rejected');
    v.(fields{k})(3,3)=edges(k)+directions(k)*1e-8; a=calculateSuitability(v,1,cfg);
    assert(~a.eligible(3,3),'A constraint violation remained eligible');
end
v=w; v.islandDistance{1}(3,3)=cfg.limits.maxCable; a=calculateSuitability(v,1,cfg); assert(a.eligible(3,3));
v.islandDistance{1}(3,3)=cfg.limits.maxCable+1e-8; a=calculateSuitability(v,1,cfg); assert(~a.eligible(3,3));
v=w; v.ecology(3,3)=cfg.limits.ecoThreshold; a=calculateSuitability(v,1,cfg);
assert(a.ecologicalExcluded(3,3)&&~a.eligible(3,3),'Assessment must independently protect sensitive habitat');
v=w; v.protected(3,3)=true; a=calculateSuitability(v,1,cfg); assert(~a.eligible(3,3));
for field={'irradiance','wave','storm','depth','ecology','pollution'}
    v=w; v.(field{1})(3,3)=NaN; a=calculateSuitability(v,1,cfg); assert(~a.eligible(3,3));
end
v=w; v.monthlyIrradiance(3,3,12)=NaN; a=calculateSuitability(v,1,cfg); assert(~a.eligible(3,3));
v=w; v.pollution(3,3)=1.1; a=calculateSuitability(v,1,cfg); assert(~a.eligible(3,3));
a=calculateSuitability(w,1,cfg);
expected=.30*(5/7)+.15*(1-1/2.5)+.20*.8+.10+.20*.8+.05*.9;
assert(abs(a.score(3,3)-expected)<1e-12,'Weighted suitability hand calculation failed');
w=generateOcean(1,7,cfg); a=calculateSuitability(w,3,cfg);
for capacity=[.1 20 21 110]
    s=optimiseSite(w,a,3,capacity,cfg); q=optimiseSite('simulate',w,a,s,cfg);
    assert(s.feasible && abs(q.capacityMW-capacity)<1e-9);
    assert(abs(q.areaKm2-capacity/125)<1e-10);
end
data=struct(); for field={'wave','storm','depth','ecology','pollution'}, data.(field{1})=w.(field{1}); end
data.irradiance=repmat(reshape(1:12,1,1,12),w.ny,w.nx,1); data.protected=w.protected;
v=generateOcean(1,7,cfg,data); a=calculateSuitability(v,3,cfg); s=optimiseSite(v,a,3,110,cfg);
q=optimiseSite('simulate',v,a,s,cfg);
assert(max(abs(q.monthlyEnergyMWh-110*.8*(1:12).*cfg.monthDays))<1e-7);
assert(abs(q.annualEnergyMWh-sum(q.monthlyEnergyMWh))<1e-8);
data.pollution(:)=1.1; rejected=false;
try
    generateOcean(1,7,cfg,data);
catch
    rejected=true;
end
assert(rejected,'Replacement indices outside [0,1] were accepted');
fprintf('PASS exact constraint boundaries, habitat protection, missing data, fractional area and monthly energy.\n');
end

function testCandidateRanking(cfg)
% A tiny peak wins for 20 MWp; a lower but broad plateau must win for 60 MWp.
[w.X,w.Y]=meshgrid(1:9,1:6); w.cellArea=.16;
w.islandDistance={ones(size(w.X))};
w.islands=struct('capacityMW',10000,'name','Test island');
a.eligible=false(size(w.X)); a.eligible(2,2:4)=true; a.eligible(4:5,6:8)=true;
a.score=nan(size(w.X)); a.score(2,2:4)=[.99 .20 .20]; a.score(4:5,6:8)=.8;
small=optimiseSite(w,a,1,20,cfg); big=optimiseSite(w,a,1,60,cfg);
assert(small.feasible && small.mask(2,2));
assert(big.feasible && all(a.score(big.indices)==.8));
assert(abs(max([big.candidates.score])-.8)<1e-12);
% Independently enumerate all 3-cell subsets and test connectivity/objective.
idx=find(a.eligible); triples=nchoosek(idx,3); best=-Inf;
for j=1:size(triples,1)
    mask=false(size(w.X)); mask(triples(j,:))=true;
    reached=false(size(mask)); reached(triples(j,1))=true;
    for k=1:3, reached=mask & conv2(double(reached),[0 1 0;1 1 1;0 1 0],'same')>0; end
    if isequal(reached,mask), best=max(best,mean(a.score(triples(j,:)))); end
end
assert(abs(max([big.candidates.score])-best)<1e-12);
% Highest-scoring component too small: it must not hide the viable plateau.
a.eligible(2,3:4)=false;
big=optimiseSite(w,a,1,60,cfg); assert(big.feasible && all(a.score(big.indices)==.8));
end
