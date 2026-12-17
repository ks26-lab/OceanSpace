function fig = OceanSpace(varargin)
% OCEANSPACE Undergraduate offshore solar simulation using nominal assumptions.
p=inputParser; addParameter(p,'Visible','on'); addParameter(p,'FramePeriod',.18);
parse(p,varargin{:}); cfg=generateOcean('config');
navy=[.025 .055 .095]; panel=[.045 .085 .135]; white=[.89 .94 .97]; muted=[.48 .63 .72];
accent=[.70 .98 .22]; screen=get(groot,'ScreenSize');
width=min(1480,screen(3)-100); height=min(840,screen(4)-100);
fig=figure('Name','OceanSpace | Academic Simulation','NumberTitle','off', ...
    'Position',[40 45 width height],'Color',navy,'Visible',p.Results.Visible, ...
    'MenuBar','none','ToolBar','none','Resize','on');
textUI(fig,[.025 .93 .22 .04],'OCEANSPACE',18,white,'bold',navy);
textUI(fig,[.025 .902 .4 .025],'Sustainable Offshore Solar Site Selection',10,muted,'normal',navy);
regionHeader=textUI(fig,[.48 .932 .27 .025],cfg.regionNames{1},11,white,'normal',navy);
statusHeader=textUI(fig,[.76 .932 .22 .025],'READY',10,accent,'bold',navy);
layerView=popupHeader({'Map: assessment','Map: solar irradiance','Map: wave exposure', ...
    'Map: bathymetry','Map: ecology','Map: storm exposure','Map: water quality'},[.49 .892 .245 .031]);
layerView.Enable='off'; layerView.Callback=@redrawView;
textUI(fig,[.04 .86 .67 .025],'ACADEMIC SIMULATION | Nominal environmental assumptions, not measured observations',9,muted,'normal',navy);
stageHeader=textUI(fig,[.04 .826 .67 .03],'Choose inputs and start the spatial assessment',11,white,'normal',navy);
ax=axes('Parent',fig,'Units','normalized','Position',[.06 .12 .65 .67]);
side=uipanel(fig,'Units','normalized','Position',[.745 .075 .237 .81], ...
    'BackgroundColor',panel,'BorderType','none');
section('01  SIMULATION INPUTS',.962);
label('Ocean / sea',.927); region=popup(cfg.regionNames,1,[.05 .881 .90 .041]);
label('Target island',.837); labelAt('Installed PV (MWp)',[.54 .837 .43 .025]);
island=popup({'Island A','Island B','Island C','Island D','Island E'},3,[.05 .793 .44 .041]);
power=uicontrol(side,'Style','edit','Units','normalized','Position',[.54 .793 .41 .041], ...
    'String',num2str(cfg.defaultPower),'BackgroundColor',[.075 .14 .21],'ForegroundColor',white,'FontSize',10);
label('Assessment month',.749);
month=popup(cellstr(string(datetime(2001,1:12,1),'MMM')),7,[.05 .705 .44 .041]);
limit=textUI(side,[.54 .702 .42 .047],'Limit: 2500 MWp',9,muted,'normal',panel);
startButton=button('START SIMULATION',[.05 .642 .90 .047],@startRun,[.14 .42 .40],white);
pauseButton=button('PAUSE',[.05 .585 .44 .042],@togglePause,[.085 .16 .23],white); pauseButton.Enable='off';
button('RESET',[.54 .585 .41 .042],@resetRun,[.085 .16 .23],muted);
section('02  ENVIRONMENTAL ASSESSMENT',.534);
envNames={'Solar irradiance','Wave exposure','Cyclone risk','Water depth','Ecology index','Pollution index'};
envValues=gobjects(1,6);
for rowIndex=1:6
    y=.505-(rowIndex-1)*.033;
    textUI(side,[.05 y .42 .024],envNames{rowIndex},9,muted,'normal',panel);
    envValues(rowIndex)=textUI(side,[.48 y .49 .024],'--',9,white,'normal',panel);
end
section('03  SITE SELECTION RESULT',.280);
readout=uicontrol(side,'Style','text','Units','normalized','Position',[.05 .055 .91 .210], ...
    'String',{'No site selected.';'Candidates will be compared by mean suitability.'}, ...
    'BackgroundColor',panel,'ForegroundColor',white,'FontSize',10,'HorizontalAlignment','left');
textUI(fig,[.04 .101 .10 .021],'04  MAP LEGEND',8,white,'bold',navy);
legendColors={[.86 .22 .31],[.88 .56 .18],[.08 .46 .52],accent};
legendNames={'Protected ecological zone','Engineering exclusion','Available ocean','Optimal deployment site'};
for legendIndex=1:4
    x=.15+(legendIndex-1)*.145;
    textUI(fig,[x .104 .010 .014],' ',8,white,'normal',legendColors{legendIndex});
    textUI(fig,[x+.014 .101 .133 .021],legendNames{legendIndex},8,white,'normal',navy);
end
status=textUI(fig,[.025 .025 .955 .035],'Academic simulation | nominal assumptions | select inputs and start',9,muted,'normal',navy);
buttonOnFigure('FIT WORLD',[.04 .074 .085 .028],@fitWorld);
inspectButton=buttonOnFigure('INSPECT SITE',[.13 .074 .095 .028],@inspectSite); inspectButton.Enable='off';
textUI(fig,[.24 .074 .48 .026],'Dotted contour: 25 km connection limit | dashed site link: straight-line screening',8,muted,'normal',navy);
busy=false; paused=false; runID=0; frame=0; stageHistory=[]; lastResult=[];
world=[]; assessment=[]; site=[];
stageNames={'Ocean world initialisation','Environmental parameter assessment','Ecological exclusion mapping', ...
    'Engineering exclusion mapping','Suitability scoring','Candidate footprint comparison', ...
    'Optimal site selection','Floating solar deployment'};
clock=timer('ExecutionMode','fixedSpacing','Period',p.Results.FramePeriod, ...
    'BusyMode','drop','TimerFcn',@tick,'ErrorFcn',@timerError);
fig.CloseRequestFcn=@closeApp;
island.Callback=@changeRegion; region.Callback=@changeRegion;
month.Callback=@changeRegion; power.Callback=@changeRegion;
fig.UserData=struct('controls',struct('region',region,'island',island,'power',power,'month',month), ...
    'start',@() startRun([],[]),'pause',@() togglePause([],[]),'reset',@() resetRun([],[]), ...
    'state',@getState,'timer',clock,'axes',ax,'layerView',layerView);
text(ax,.5,.52,'OFFSHORE SITE ASSESSMENT','Units','normalized','HorizontalAlignment','center', ...
    'Color',white,'FontSize',14);
text(ax,.5,.46,'Select a region and installed capacity to begin','Units','normalized', ...
    'HorizontalAlignment','center','Color',muted,'FontSize',10);
ax.Color=navy; ax.XColor=muted; ax.YColor=muted; ax.XTick=[]; ax.YTick=[];

    function h=textUI(parent,pos,value,size,color,weight,bg)
        h=uicontrol(parent,'Style','text','Units','normalized','Position',pos,'String',value, ...
            'FontName','Segoe UI','FontSize',size,'FontWeight',weight,'BackgroundColor',bg, ...
            'ForegroundColor',color,'HorizontalAlignment','left');
    end
    function section(value,y)
        textUI(side,[.05 y .91 .028],value,9,white,'bold',panel);
    end
    function label(value,y)
        labelAt(value,[.05 y .9 .026]);
    end
    function labelAt(value,pos)
        textUI(side,pos,value,9,muted,'normal',panel);
    end
    function h=popup(items,value,pos)
        h=uicontrol(side,'Style','popupmenu','Units','normalized','Position',pos, ...
            'String',items,'Value',value,'BackgroundColor',[.075 .14 .21], ...
            'ForegroundColor',white,'FontName','Segoe UI','FontSize',10);
    end
    function h=popupHeader(items,pos)
        h=uicontrol(fig,'Style','popupmenu','Units','normalized','Position',pos, ...
            'String',items,'Value',1,'BackgroundColor',panel,'ForegroundColor',white,'FontSize',9);
    end
    function h=button(value,pos,callback,bg,color)
        h=uicontrol(side,'Style','pushbutton','Units','normalized','Position',pos,'String',value, ...
            'Callback',callback,'BackgroundColor',bg,'ForegroundColor',color,'FontSize',9,'FontWeight','bold');
    end
    function h=buttonOnFigure(value,pos,callback)
        h=uicontrol(fig,'Style','pushbutton','Units','normalized','Position',pos,'String',value, ...
            'Callback',callback,'BackgroundColor',panel,'ForegroundColor',muted,'FontSize',8);
    end
    function changeRegion(~,~)
        if busy, return; end
        resetRun([],[]); updateLimit([],[]);
        regionHeader.String=cfg.regionNames{region.Value};
        status.String='Inputs changed. Start a new spatial assessment.';
    end
    function updateLimit(~,~)
        limit.String=sprintf('Limit: %.0f MWp\nPlanning assumption',cfg.islands(island.Value).capacityMW);
    end
    function controlsEnabled(value)
        region.Enable=value; island.Enable=value; power.Enable=value; month.Enable=value; startButton.Enable=value;
        layerView.Enable=value;
    end
    function startRun(~,~)
        if busy, return; end
        request=str2double(power.String); i=island.Value;
        if ~isfinite(request)||~isreal(request)||request<=0
            reject('Enter a positive finite installed capacity in MWp.'); return;
        end
        if request>cfg.islands(i).capacityMW
            reject(sprintf('Infeasible: %.0f MWp exceeds %s limit of %.0f MWp.',request,island.String{i},cfg.islands(i).capacityMW)); return;
        end
        runID=runID+1; busy=true; paused=false; frame=0; stageHistory=[]; lastResult=[];
        layerView.Value=1;
        world=[]; assessment=[]; site=[]; controlsEnabled('off'); pauseButton.Enable='on';
        inspectButton.Enable='off'; pauseButton.String='PAUSE';
        readout.String={'Assessing the ocean...';'Protected areas cannot be traded for yield.'};
        for k=1:6, envValues(k).String='--'; end
        statusHeader.String='RUNNING'; start(clock);
    end
    function reject(message)
        resetRun([],[]); status.String=message; statusHeader.String='INPUT REJECTED';
        readout.String={'NO DEPLOYMENT';message};
    end
    function yes=checkpoint(id)
        drawnow;
        while isvalid(fig) && busy && paused && runID==id, pause(.04); drawnow; end
        yes=isvalid(fig)&&busy&&runID==id;
    end
    function tick(~,~)
        if ~busy||paused||~isvalid(fig), return; end
        id=runID;
        try
            frame=frame+1; r=region.Value; i=island.Value; m=month.Value;
            if frame==1
                world=generateOcean(r,m,cfg); world.targetIsland=i;
                if ~checkpoint(id), return; end
                stage=1; progress=1;
            elseif frame<=7
                stage=2; progress=(frame-1)/6;
                if frame==2, updateEnvironment([]); end
            elseif frame<=10
                if frame==8, assessment=calculateSuitability(world,i,cfg); updateEnvironment([]); end
                stage=3; progress=(frame-7)/3;
            elseif frame<=13
                stage=4; progress=(frame-10)/3;
            elseif frame<=15
                stage=5; progress=1;
            elseif frame<=21
                if frame==16
                    stageHeader.String='06 / 08   COMPARING CONNECTED FOOTPRINTS'; drawnow;
                    site=optimiseSite(world,assessment,i,str2double(power.String),cfg,@() checkpoint(id));
                    if ~checkpoint(id), return; end
                    lastResult=optimiseSite('simulate',world,assessment,site,cfg); site.summary=lastResult;
                end
                stage=6; progress=(frame-15)/6;
            elseif frame<=24
                stage=7; progress=1;
                if frame==22 && site.feasible, showResult(); end
            else
                stage=8; progress=min(1,(frame-24)/20);
            end
            if ~checkpoint(id), return; end
            if isempty(stageHistory)||stageHistory(end)~=stage, stageHistory(end+1)=stage; end
            animateOcean(ax,world,assessment,site,stage,progress);
            regionHeader.String=world.regionName;
            stageHeader.String=sprintf('%02d / 08   %s',stage,upper(stageNames{stage}));
            if stage==2
                layers={'SOLAR IRRADIANCE','WAVE EXPOSURE','WATER DEPTH','ECOLOGICAL SENSITIVITY','STORM RISK','MARINE POLLUTION'};
                stageHeader.String=['02 / 08   ASSESSING ' layers{min(6,ceil(progress*6))}];
            end
            status.String=sprintf('%s | %s | %s',world.regionName,island.String{i},month.String{m});
            status.String=['ACADEMIC NOMINAL DATA | ' status.String];
            drawnow;
            if ~isvalid(fig)||runID~=id, return; end
            if frame==21 && ~site.feasible, finish(['INFEASIBLE: ' site.reason]);
            elseif frame>=44, finish('COMPLETE | Best feasible candidate selected and deployment simulated.'); end
        catch err
            if isvalid(fig), finish(['ERROR: ' err.message]); end
        end
    end
    function updateEnvironment(q)
        if isempty(q)
            if isempty(assessment)
                mask=world.waterMask & world.islandDistance{island.Value}<=cfg.limits.maxCable;
            else
                mask=assessment.assessedMask;
            end
            if ~any(mask(:)), mask=world.waterMask; end
            means=@(A) mean(A(mask),'omitnan');
            vals=[means(world.irradiance),means(world.wave),means(world.storm), ...
                means(world.depth),means(world.ecology),means(world.pollution)];
        else
            vals=[q.meanIrradiance,q.wave,q.storm,q.depth,q.ecology,q.pollution];
        end
        envValues(1).String=sprintf('%.1f kWh/m2/day',vals(1));
        envValues(2).String=sprintf('%.2f m | limit %.1f',vals(2),cfg.limits.maxWave);
        envValues(3).String=sprintf('%.2f / 1 | limit %.2f',vals(3),cfg.limits.maxStorm);
        envValues(4).String=sprintf('%.0f m | range 10-120',vals(4));
        envValues(5).String=sprintf('%.2f / 1 | lower is better',vals(5));
        envValues(6).String=sprintf('%.2f / 1 | lower is better',vals(6));
        for n=1:6, if ~isfinite(vals(n)), envValues(n).String='-- data missing'; end; end
    end
    function showResult()
        q=lastResult; updateEnvironment(q);
        readout.String={sprintf('Site OPT-%02d | suitable in this model',q.siteID); ...
            sprintf('Suitability: %.1f / 100',100*q.suitability); ...
            sprintf('Installed capacity: %.0f MWp',q.capacityMW); ...
            sprintf('Annual energy: %.1f GWh',q.annualEnergyMWh/1000); ...
            sprintf('Deployment area: %.2f km2',q.areaKm2); ...
            sprintf('Location: (%.1f, %.1f) km',q.centroid); ...
            'Environmental constraints: passed'; ...
            sprintf('Compared %d connected footprints',q.candidateCount)};
        readout.TooltipString=sprintf('%s\nAvailable area %.1f km2; coast distance %.1f km',q.selectionReason,q.componentAreaKm2,q.distanceKm);
    end
    function finish(message)
        stop(clock); busy=false; paused=false; controlsEnabled('on'); pauseButton.Enable='off'; pauseButton.String='PAUSE';
        status.String=message;
        if ~isempty(lastResult) && lastResult.feasible
            statusHeader.String='SIMULATION COMPLETE';
            inspectButton.Enable='on'; showResult();
        else
            statusHeader.String='NO DEPLOYMENT'; readout.String={'NO FEASIBLE SITE';message};
        end
    end
    function togglePause(~,~)
        if ~busy, return; end
        paused=~paused;
        if paused, pauseButton.String='RESUME'; statusHeader.String='PAUSED';
        else, pauseButton.String='PAUSE'; statusHeader.String='RUNNING'; end
    end
    function resetRun(~,~)
        runID=runID+1; stop(clock); busy=false; paused=false; frame=0; stageHistory=[]; lastResult=[];
        world=[]; assessment=[]; site=[]; layerView.Value=1;
        controlsEnabled('on'); pauseButton.Enable='off'; pauseButton.String='PAUSE'; inspectButton.Enable='off';
        layerView.Enable='off';
        cla(ax); stageHeader.String='Ready for a new spatial assessment';
        readout.String={'No site selected.'}; status.String='Reset complete.'; statusHeader.String='READY';
        for k=1:6, envValues(k).String='--'; end
    end
    function fitWorld(~,~)
        if isempty(world), xlim(ax,[0 cfg.domain.widthKm]); ylim(ax,[0 cfg.domain.heightKm]);
        else, xlim(ax,[0 world.x(end)+world.dx/2]); ylim(ax,[0 world.y(end)+world.dy/2]); end
    end
    function redrawView(~,~)
        if busy||isempty(world), return; end
        if layerView.Value==1
            stage=1;
            if ~isempty(assessment), stage=5; end
            if ~isempty(site)&&site.feasible, stage=8; end
            animateOcean(ax,world,assessment,site,stage,1);
            stageHeader.String='ASSESSMENT MAP | existing exclusions and selected footprint';
        else
            animateOcean(ax,world,assessment,site,2,(layerView.Value-1)/6);
            stageHeader.String=upper(layerView.String{layerView.Value});
        end
    end
    function inspectSite(~,~)
        if isempty(site)||~site.feasible, return; end
        xx=world.X(site.indices); yy=world.Y(site.indices);
        extent=max(3,max([max(xx)-min(xx),max(yy)-min(yy)])*.8);
        cx=mean(xx); cy=mean(yy);
        xlim(ax,[max(0,cx-extent) min(world.x(end)+world.dx/2,cx+extent)]);
        ylim(ax,[max(0,cy-extent) min(world.y(end)+world.dy/2,cy+extent)]);
    end
    function s=getState()
        s=struct('busy',busy,'paused',paused,'frame',frame,'stages',stageHistory, ...
            'result',lastResult,'status',status.String,'world',world,'site',site,'assessment',assessment);
    end
    function timerError(~,~)
        if isvalid(fig), finish('ERROR: simulation timer stopped. Reset to retry.'); end
    end
    function closeApp(~,~)
        runID=runID+1; busy=false; paused=false; stop(clock); delete(clock); delete(fig);
    end
end
