% Problem Description: Take in a fixed schedule and user-inputted events 
% with a name, target hours, importance, and due day to find the best times 
% to study/work on each event within reasonable hours and with no overlap  
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

% Load in given schedule, clean and interpret data
cleanedSchedule = 'initial_course_schedule1.csv';
[statusGrid, labeledGrid] = load_and_clean(cleanedSchedule);

% Begin task collection
fprintf('---Automated Course & Study-Block Optimizer (Half-Hour Intervals) ---\n');
fprintf('Please enter your study tasks below. Durations should be in 0.5-hour increments.\n');

taskNames = strings(0,1);
taskHours = zeros(0,1);
taskImportance = zeros(0,1);
taskDueDays = zeros(0,1);

addMore = "Y";

% Acquire event info with checks
while upper(strtrim(addMore)) == "Y"
    taskName = string(strtrim(input('Task/Exam Name (i.e, ME 20000 Exam 1): ', 's')));
    while strlength(taskName) == 0 
        taskName = string(strtrim(input('Error: No name detected. Please enter a task name: ','s')));
    end

    hourGoal = input('Target Study Hours: ');
    while isempty(hourGoal) || ~isnumeric(hourGoal) || hourGoal <= 0 || hourGoal > 25 || mod(hourGoal, 0.5) ~= 0 
        hourGoal = input('Error: Please enter a positive number that is a multiple of 0.5: ');
    end

    importance = input('Importance Level (1 = Low to 10 = Crucial): ');
    while isempty(importance) || ~isnumeric(importance) || importance < 1 || importance > 10 || mod(importance, 1) ~= 0
        importance = input('Error: Enter an integer from 1 to 10: ');
    end

    dueDate = input('Due Date (1 = Mon, 2 = Tues, 3 = Wed, etc): ');
    while isempty(dueDate) || ~isnumeric(dueDate) || dueDate < 1 || dueDate > 7 || mod(dueDate,1) ~= 0
        dueDate = input('Error: Please enter an integer between 1 (Mon) and 7 (Sun): ');
    end

    taskNames(end+1,1) = taskName;
    taskHours(end+1,1) = hourGoal;
    taskImportance(end+1,1) = importance;
    taskDueDays(end+1,1) = dueDate;

    addMore = string(input('\nAdd another task? (Y/N): ','s'));
    fprintf('\n');
end

% Scale new events
taskTable = weighted_values(taskNames, taskHours, taskImportance, taskDueDays);

% Optimize study blocks within reasonable hours
earliestHour = 8.0;
latestHour = 24.0;
maxDailyHours = 3.5;

[statusGrid, labeledGrid, unscheduledLog] = optimize_study_blocks(statusGrid,labeledGrid, taskTable,earliestHour,latestHour,maxDailyHours);

% Export and summarize revised schedule
outputFile = 'revised_schedule.csv';
export_and_summarize(statusGrid, labeledGrid, taskTable, unscheduledLog,outputFile);

% ==================== Local User-Defined Functions ====================

function [statusGrid, labeledGrid] = load_and_clean(file)
    % load_and_clean reads and validates the given file into 48x7 matrices
    if ~isfile(file)
        error('Schedule file "%s" not found in current folder.',file);
    end

    table = readmatrix(file, 'OutputType', 'string', 'NumHeaderLines',1);
    statusGrid = zeros(48,7);
    labeledGrid = repmat("Free",48,7);
    dayList = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"];

    % Check if day entry is valid
    for i=1:size(table,1) 
        dayStr = lower(strtrim(table(i,1)));
        if strlength(dayStr) < 3
            warning('Row %d skipped: invalid day entry.',i);
            continue;
        end

        dayIdx = find(startsWith(dayList, dayStr),1);

        if isempty(dayIdx)
            warning('Row %d skipped: unrecognized day "%s".', i, table(i,1));
            continue;
        end
        
        % Convert time to decimals and check if time range is valid
        startDec = parse_decimal_hour(table(i,2));
        endDec = parse_decimal_hour(table(i,3));

        if isnan(startDec) || isnan(endDec) || startDec < 0 || endDec > 24 || startDec >= endDec
            warning('Row %d skipped: invalid time range', i);
            continue;
        end 

        rStart = round(startDec * 2) + 1;
        rEnd = round(endDec * 2);
        evName = strtrim(table(i,4));

        statusGrid(rStart:rEnd, dayIdx) = 1;
        labeledGrid(rStart:rEnd, dayIdx) = evName;
    end
end

function decHour = parse_decimal_hour(val)
% Takes given hour and converts to proper numeric hours
    if isnumeric(val)
        decHour = double(val);
    else
        txt = strtrim(string(val));
        % Checks if time was written with a colon (9:30)
        if contains(txt,":")
            parts = split(txt,":");
            decHour = str2double(parts(1)) + str2double(parts(2))/60;
        else 
            decHour = str2double(txt);
        end
    end
end

function taskTable = weighted_values(names, hours, importance, dueDate)
% Calculates the priority of certain tasks based on due date, importance,
% and urgency
    urgency = 8 - dueDate;
    weighting = (2.5.* importance) + (1.5 .* urgency);
    taskTable = table(names, hours, importance, dueDate, weighting, 'VariableNames',{'Name','HoursNeeded','Importance','DueDay','Weight'});
end

function export_and_summarize(statusGrid, labeledGrid, taskTable, unscheduledLog, outputFile)
% Exports revised CSV file, prints a summary to the command window, and
% plots a graph of the revised schedule
    days = {'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'}; 
    times = strings(48,1);

    for r = 1:48
        mins1 = (r-1)*30;
        mins2 = r*30;
        times(r) = sprintf('%02d:%02d - %02d:%02d',floor(mins1/60), mod(mins1,60), floor(mins2/60), mod(mins2,60));
    end
    
    % Makes table using days of the week as headers and labeledGrid as
    % body, exports as csv
    outTable = array2table(labeledGrid, 'VariableNames',days);
    outTable = addvars(outTable,times,'Before', 1, 'NewVariableNames', 'TimeSlot');
    writetable(outTable, outputFile);
    
    % Finds number of fixed, study, and free hours for summary
    fixedHrs = sum(statusGrid(:) == 1) * 0.5;
    studyHrs = sum(statusGrid(:) == 2) * 0.5;
    freeHrs = sum(statusGrid(:) == 0) * 0.5;

    fprintf('==================== WEEKLY SCHEDULE SUMMARY ====================\n');
    fprintf('Fixed Commitments : %5.1f hrs\n', fixedHrs);
    fprintf('Assigned Study    : %5.1f hrs\n', studyHrs);
    fprintf('Remaining Free    : %5.1f hrs\n', freeHrs);
    fprintf('Revised schedule exported to: %s\n\n', outputFile);

    disp('Prioritized Task Weights:');
    disp(sortrows(taskTable, 'Weight', 'descend'));

    if ~isempty(unscheduledLog)
        fprintf('WARNING - Unscheduled Overflow:\n');
        for k = 1:numel(unscheduledLog)
            fprintf('  * %s\n', unscheduledLog(k));
        end
    end

    % Plots time grid using statusGrid
    figure('Name', 'Optimized Weekly Study Schedule', 'Color', 'w');
    imagesc(statusGrid(15:48, :));
    colormap([0.93 0.94 0.96; 0.20 0.35 0.55; 0.25 0.68 0.45]);
    clim([0 2]);
    ax = gca;
    ax.XColor = 'k';
    ax.YColor = 'k';
    xticks(1:7);
    xticklabels(days);
    yticks(0.5:2:34.5);
    yticklabels(compose('%02d:00',7:24));
    title('Optimized Weekly Schedule (Gray = Free, Blue = Fixed, Green = Study)', 'Color','k');
    xlabel('Day of Week','Color','k');
    ylabel('Half-Hour Time Block','Color','k');
    grid off;
    hold on;
    xline(0.5:1:7.5, 'Color', [0.70 0.70 0.70], 'LineWidth', 1.0);
    yline(0.5:2:34.5, 'Color', [0.70 0.70 0.70], 'LineWidth', 1.0);
    hold off;
end