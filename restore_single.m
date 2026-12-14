
clear all; close all; clc;

nImg = 24;

if ~exist("results","dir"), mkdir("results"); end
if ~exist("results/enhanced","dir"), mkdir("results/enhanced"); end
if ~exist("results/comparisons","dir"), mkdir("results/comparisons"); end

names = cell(nImg,1);
mDeg = zeros(nImg,7);
mEnh = zeros(nImg,7);

for k = 1:nImg

    names{k} = sprintf("kodim%02d",k);

    % read the degraded image
    deg = imread("project_images/degraded/degraded_" + names{k} + ".png");

    in = double(deg);

    [rows,cols] = size(in);

    % Step 1: noise characterization (degraded image only)
    % gray-level histogram
    h = zeros(1,256);
    for i = 1:rows
        for j = 1:cols
            pix = in(i,j);
            h(pix+1) = h(pix+1) + 1;
        end
    end

    % impulse noise = spikes at gray levels 0 and 255
    excessB = max(0,h(1)-h(2));
    excessW = max(0,h(256)-h(255));
    impDens = (excessB + excessW) / (rows*cols);

    % Gaussian-type noise level (robust MAD estimate of the residual to the 3x3 median)
    med1 = myMedFilt(in,3);
    res = in - med1;
    valid = in > 0 & in < 255;
    r = res(valid);
    sigma = 1.4826 * median(abs(r - median(r)));

    % Step 2: impulse noise removal (3x3 median filter)
    x = med1;
    extFrac = sum(x(:) <= 0 | x(:) >= 255) / numel(x);
    if extFrac > 0.005
        x = myMedFilt(x,3);
    end

    % Step 3: mixed-noise filtering (alpha-trimmed mean filter)
    % larger window for heavy impulse noise or strong Gaussian-type noise
    if impDens > 0.15 || sigma > 10
        m = 5;
    else
        m = 3;
    end
    mn = m*m;
    half = min(max(ceil(impDens*mn),1),floor((mn-1)/2));
    d = 2*half;
    x = myAlphaTrimFilt(x,m,d);

    % Step 4: residual Gaussian noise reduction (adaptive to local detail)
    % geometric mean filter
    xg = myGeoMeanFilt(x,3);

    if sigma > 10
        % local standard deviation (5x5) of the filtered image: flat areas have a
        % low value (only residual noise), textured areas and edges a high one
        K5 = ones(5)/25;
        xp = padarray(x,[2 2],"replicate");
        mu = conv2(xp,K5,"valid");
        mu2 = conv2(xp.^2,K5,"valid");
        sL = sqrt(max(mu2 - mu.^2,0));

        % detail weight a: 0 in flat areas, 1 in strongly textured areas
        % (thresholds are relative to the estimated noise level)
        a = (sL - 0.4*sigma) / (0.5*sigma);
        a(a < 0) = 0;
        a(a > 1) = 1;
        ap = padarray(a,[2 2],"replicate");
        a = conv2(ap,K5,"valid");

        % strong smoothing: 5x5 binomial (Gaussian-like) weighted averaging
        w1 = [1 4 6 4 1];
        W = w1' * w1 / 256;
        xp = padarray(xg,[2 2],"replicate");
        xs = conv2(xp,W,"valid");

        % flat areas use the strongly smoothed image, textured areas keep more detail
        x = (1 - a) .* xs + a .* xg;
    else
        x = xg;
    end

    % Step 5: Laplacian sharpening (simplified filter from the lecture)
    S = [0 -1 0; -1 5 -1; 0 -1 0];
    xp = padarray(x,[1 1],"replicate");
    x = conv2(xp,S,"valid");

    % round, clip and convert to 8-bit
    out = round(x);
    out(out < 0) = 0;
    out(out > 255) = 255;

    enh = uint8(out);
    imwrite(enh,char("results/enhanced/" + names{k} + "_enhanced.png"));

    % evaluation: the clean image is read only here
    cle = imread("project_images/clean/" + names{k} + ".png");

    % [PSNR MSE SSIM MS-SSIM BRISQUE NIQE PIQE]
    mDeg(k,:) = [psnr(deg,cle) immse(deg,cle) ssim(deg,cle) multissim(deg,cle) brisque(deg) niqe(deg) piqe(deg)];
    mEnh(k,:) = [psnr(enh,cle) immse(enh,cle) ssim(enh,cle) multissim(enh,cle) brisque(enh) niqe(enh) piqe(enh)];

    % side-by-side comparison, full resolution: Original | Degraded | Enhanced
    gap = uint8(255*ones(rows,10));
    comp = [cle gap deg gap enh];
    imwrite(comp,char("results/comparisons/" + names{k} + "_comparison.png"));

    fprintf("%s done | impulse density = %.3f, sigma = %.2f, d = %d | PSNR %.2f -> %.2f\n", ...
        names{k},impDens,sigma,d,mDeg(k,1),mEnh(k,1));

end

% Table 1 (degraded) and Table 2 (enhanced) with an Average row
varNames = ["PSNR","MSE","SSIM","MSSSIM","BRISQUE","NIQE","PIQE"];
rowNames = [string(names); "Average"];

T1 = array2table([mDeg; mean(mDeg,1)],"VariableNames",varNames,"RowNames",rowNames);
T2 = array2table([mEnh; mean(mEnh,1)],"VariableNames",varNames,"RowNames",rowNames);

writetable(T1,"results/Table1_degraded.csv","WriteRowNames",true);
writetable(T2,"results/Table2_enhanced.csv","WriteRowNames",true);

disp("Table 1: Degraded image statistics"); disp(T1);
disp("Table 2: Enhanced image statistics"); disp(T2);

% m x m median filter with replicated borders
function out = myMedFilt(in,n)

pSz = (n-1)/2;

inp = padarray(in,[pSz pSz],"replicate");

[rows,cols] = size(inp);

outp = zeros(rows,cols);

for i = pSz+1:rows-pSz
    for j = pSz+1:cols-pSz
        neigh = inp(i-pSz:i+pSz,j-pSz:j+pSz);
        outp(i,j) = median(neigh,"all");
    end
end

out = outp(pSz+1:rows-pSz,pSz+1:cols-pSz);

end

% alpha-trimmed mean filter: remove d/2 lowest and d/2 highest values, average the rest
function out = myAlphaTrimFilt(in,n,d)

pSz = (n-1)/2;

inp = padarray(in,[pSz pSz],"replicate");

[rows,cols] = size(inp);

outp = zeros(rows,cols);

t = d/2;

for i = pSz+1:rows-pSz
    for j = pSz+1:cols-pSz
        neigh = inp(i-pSz:i+pSz,j-pSz:j+pSz);
        v = sort(neigh(:));
        outp(i,j) = mean(v(t+1:end-t));
    end
end

out = outp(pSz+1:rows-pSz,pSz+1:cols-pSz);

end

% geometric mean filter, computed through the mean of the logarithms
function out = myGeoMeanFilt(in,n)

pSz = (n-1)/2;

inp = padarray(in,[pSz pSz],"replicate");

[rows,cols] = size(inp);

outp = zeros(rows,cols);

for i = pSz+1:rows-pSz
    for j = pSz+1:cols-pSz
        neigh = max(inp(i-pSz:i+pSz,j-pSz:j+pSz),1);
        outp(i,j) = exp(mean(log(neigh),"all"));
    end
end

out = outp(pSz+1:rows-pSz,pSz+1:cols-pSz);

end
