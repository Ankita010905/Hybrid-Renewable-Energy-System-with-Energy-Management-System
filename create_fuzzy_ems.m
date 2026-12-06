% create_fuzzy_ems_v2.m
% Sugeno fuzzy EMS that decides HOW MUCH of the power imbalance the battery
% should take (participation factor k, 0..1) from the imbalance and the SOC.
% The size of the current comes from the power balance, so the grid power
% stays close to zero when k = 1.   Requires the Fuzzy Logic Toolbox.
%
% Inputs : Pnet = P_PV - P_Load (W)    [-6000 6000]
%          SOC  (%)                    [0 100]
% Output : k    (0 = battery idle, 1 = battery takes the whole imbalance)

fis = sugfis('Name','BatteryFuzzyEMS_k', ...
    'AndMethod','min','OrMethod','max', ...
    'ImplicationMethod','prod','AggregationMethod','sum', ...
    'DefuzzificationMethod','wtaver');

% ---- Input 1: net power ------------------------------------------------
fis = addInput(fis,[-6000 6000],'Name','Pnet');
fis = addMF(fis,'Pnet','trapmf',[-6000 -6000 -400 -100],'Name','Deficit');  % 1
fis = addMF(fis,'Pnet','trimf', [-300 0 300],            'Name','Balanced'); % 2
fis = addMF(fis,'Pnet','trapmf',[100 400 6000 6000],     'Name','Surplus');  % 3

% ---- Input 2: SOC ------------------------------------------------------
fis = addInput(fis,[0 100],'Name','SOC');
fis = addMF(fis,'SOC','trapmf',[0 0 20 35],     'Name','Low');               % 1
fis = addMF(fis,'SOC','trimf', [25 55 85],      'Name','Med');               % 2
fis = addMF(fis,'SOC','trapmf',[75 90 100 100], 'Name','High');              % 3

% ---- Output: participation factor (constant = singleton) ---------------
fis = addOutput(fis,[0 1],'Name','k');
fis = addMF(fis,'k','constant',0,   'Name','Zero');                          % 1
fis = addMF(fis,'k','constant',0.5, 'Name','Half');                          % 2
fis = addMF(fis,'k','constant',1,   'Name','Full');                          % 3

% ---- Rules: [Pnet SOC k weight AND(1)] ----------------------------------
rules = [ ...
    1 1 1 1 1;   % deficit, SOC low   -> battery idle (protect it)
    1 2 3 1 1;   % deficit, SOC med   -> battery covers the whole deficit
    1 3 3 1 1;   % deficit, SOC high  -> battery covers the whole deficit
    2 1 1 1 1;   % balanced, any SOC  -> idle
    2 2 1 1 1;
    2 3 1 1 1;
    3 1 3 1 1;   % surplus, SOC low   -> battery absorbs the whole surplus
    3 2 3 1 1;   % surplus, SOC med   -> battery absorbs the whole surplus
    3 3 2 1 1];  % surplus, SOC high  -> absorbs half (taper near full)
fis = addRule(fis,rules);

writeFIS(fis,'BatteryFuzzyEMS_k');
assignin('base','fis',fis);          % the Fuzzy Logic Controller block reads 'fis'

% Quick checks
figure; gensurf(fis);
disp(evalfis(fis,[ 3100 60]));       % expect 1
disp(evalfis(fis,[ -900 60]));       % expect 1
disp(evalfis(fis,[   50 60]));       % expect close to 0
disp(evalfis(fis,[ 3100 88]));       % expect between 0.5 and 1 (taper)