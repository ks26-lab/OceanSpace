function animateOcean(ax,w,a,site,stage,progress)
% One map for all eight stages, with four explicit environmental classes.
cla(ax); hold(ax,'on'); blue=[.055 .23 .34]; teal=[.08 .46 .52]; green=[.70 .98 .22];
red=[.86 .22 .31]; amber=[.88 .56 .18]; values=min(w.depth/150,1);
if stage==2
    fields={'irradiance','wave','depth','ecology','storm','pollution'};
    k=min(6,max(1,ceil(progress*6))); values=w.(fields{k});
    finite=values(w.waterMask & isfinite(values));
    if ~isempty(finite), values=(values-min(finite))/max(eps,max(finite)-min(finite)); end
elseif stage>=5
    values=a.score;
end
values(~isfinite(values))=0; rgb=zeros([size(values),3]);
for c=1:3, rgb(:,:,c)=blue(c)+(teal(c)-blue(c))*values; end
if stage>=4, rgb=paint(rgb,a.riskExcluded|a.coastalExcluded|a.unknown,amber,1); end
if stage>=3
    opacity=1; if stage==3, opacity=progress; end
    rgb=paint(rgb,a.ecologicalExcluded,red,opacity);
end
if stage>=7 && site.feasible, rgb=paint(rgb,site.mask,green,1); end
image(ax,w.x,w.y,rgb); set(ax,'YDir','normal');
for i=1:5
    color=[.20 .28 .33]; edge=[.44 .58 .63];
    if i==w.targetIsland, color=[.37 .40 .32]; edge=[.84 .87 .68]; end
    poly=w.islands(i).poly; fill(ax,poly(:,1),poly(:,2),color,'EdgeColor',edge,'LineWidth',1.1);
    center=w.islands(i).centroid;
    text(ax,center(1),center(2),w.islands(i).id,'Color',[.94 .97 1], ...
        'FontWeight','bold','HorizontalAlignment','center','FontSize',11);
end
if stage>=5
    contour(ax,w.x,w.y,double(a.assessedMask),[.5 .5],'Color',[.48 .67 .74],'LineStyle',':');
end
if stage==6 && site.feasible
    for j=1:max(1,ceil(progress*numel(site.candidates)))
        idx=site.candidates(j).indices;
        plot(ax,mean(w.X(idx)),mean(w.Y(idx)),'o','Color',[.6 .84 .87],'MarkerSize',5);
    end
end
if stage>=7 && site.feasible
    contour(ax,w.x,w.y,double(site.mask),[.5 .5],'Color',green,'LineWidth',2);
    q=site.summary; center=q.centroid;
    plot(ax,[center(1) q.coastPoint(1)],[center(2) q.coastPoint(2)],':','Color',green);
    plot(ax,center(1),center(2),'o','Color',green,'MarkerSize',15,'LineWidth',1.5);
    tx=min(82,max(4,center(1)+5)); ty=min(95,center(2)+6);
    plot(ax,[center(1) tx],[center(2) ty],'-','Color',green);
    text(ax,tx,ty,sprintf('OPTIMAL DEPLOYMENT REGION\nOPT-%02d | %.0f MWp',site.selectedID,q.capacityMW), ...
        'Color',green,'BackgroundColor',[.035 .08 .13],'Margin',5,'FontSize',9,'FontWeight','bold');
    if stage==8
        idx=site.indices(1:max(1,ceil(progress*numel(site.indices))));
        plot(ax,w.X(idx),w.Y(idx),'s','MarkerSize',4, ...
            'MarkerFaceColor',[.04 .16 .23],'MarkerEdgeColor',[.90 1 .70]);
    end
end
axis(ax,'equal'); xlim(ax,[0 w.x(end)+w.dx/2]); ylim(ax,[0 w.y(end)+w.dy/2]);
xlabel(ax,'East (km)'); ylabel(ax,'North (km)');
ax.XColor=[.48 .64 .71]; ax.YColor=ax.XColor; ax.Color=[.025 .075 .12];
ax.FontSize=9; ax.TickDir='out'; box(ax,'on');
end

function rgb=paint(rgb,mask,color,opacity)
for c=1:3
    A=rgb(:,:,c); A(mask)=(1-opacity)*A(mask)+opacity*color(c); rgb(:,:,c)=A;
end
end
