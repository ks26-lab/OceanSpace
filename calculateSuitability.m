function assessment = calculateSuitability(world, island, cfg)
% CALCULATESUITABILITY Six bounded benefit layers with hard engineering exclusions.
validateattributes(island,{'numeric'},{'scalar','integer','>=',1,'<=',5});
weights=cfg.weights;
assert(numel(weights)==6 && all(isfinite(weights)) && all(weights>=0) && abs(sum(weights)-1)<1e-10);
L=cfg.limits; water=world.waterMask;
% Absolute ranges preserve comparisons across seasons and regions.
G=clip(world.irradiance/7);
W=1-clip(world.wave/L.maxWave);
C=1-world.storm;
% Triangular mooring preference; both too shallow and too deep are excluded.
D=clip(1-abs(world.depth-45)/75);
V=1-world.ecology; P=1-world.pollution;
assessment.benefits=cat(3,G,W,C,D,V,P);
assessment.score=weights(1)*G+weights(2)*W+weights(3)*C+weights(4)*D+weights(5)*V+weights(6)*P;
assessment.ecologicalExcluded=water & (world.protected | world.ecology>=L.ecoThreshold);
assessment.riskExcluded=water & (world.wave>L.maxWave | world.storm>L.maxStorm ...
    | world.depth<L.minDepth | world.depth>L.maxDepth);
assessment.unknown=water & ~all(isfinite(assessment.benefits),3) | water & ~all(isfinite(world.monthlyIrradiance),3);
% Indices have a physical contract [0,1]; invalid values never become favourable sites.
invalid=world.irradiance<0 | world.wave<0 | world.depth<0 | world.storm<0 | world.storm>1 ...
    | world.ecology<0 | world.ecology>1 | world.pollution<0 | world.pollution>1;
assessment.unknown=assessment.unknown | water & invalid;
assessment.coastalExcluded=water & world.coastDistance<L.coastalBuffer;
assessment.assessedMask=water & world.islandDistance{island}<=L.maxCable;
assessment.excluded=assessment.ecologicalExcluded | assessment.riskExcluded | assessment.coastalExcluded | assessment.unknown;
% Score/classify the entire ocean. The beneficiary's cable limit is a separate constraint.
assessment.available=water & ~assessment.excluded & isfinite(assessment.score);
assessment.eligible=assessment.assessedMask & assessment.available;
assessment.connectionExcluded=assessment.available & ~assessment.assessedMask;
assessment.excludedPercent=100*nnz(assessment.assessedMask & assessment.excluded)/max(1,nnz(assessment.assessedMask));
assessment.score(~water)=NaN;
[gx,gy]=ocean_derivatives(world.irradiance,world.dx,world.dy);
assessment.irradianceGradient=hypot(gx,gy);
[gx,gy]=ocean_derivatives(assessment.score,world.dx,world.dy);
assessment.suitabilityGradient=hypot(gx,gy);
% G * km2 converts kWh/m2/day into GWh/day.
assessment.integratedResourceGWhDay=sum(world.irradiance(assessment.assessedMask))*world.cellArea;
end

function B=clip(A)
B=min(1,max(0,A));
B(~isfinite(A))=NaN;
end

function [gx,gy]=ocean_derivatives(A,dx,dy)
gx=derivative(A,dx); gy=derivative(A',dy)';
end

function d=derivative(A,h)
left=[nan(size(A,1),1),A(:,1:end-1)]; right=[A(:,2:end),nan(size(A,1),1)];
d=nan(size(A)); both=isfinite(A)&isfinite(left)&isfinite(right);
d(both)=(right(both)-left(both))/(2*h);
forward=isfinite(A)&~isfinite(left)&isfinite(right);
d(forward)=(right(forward)-A(forward))/h;
backward=isfinite(A)&isfinite(left)&~isfinite(right);
d(backward)=(A(backward)-left(backward))/h;
end
