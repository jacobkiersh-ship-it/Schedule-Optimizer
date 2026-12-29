function [statusGrid, labeledGrid, unscheduledLog] = optimize_study_blocks(statusGrid,labeledGrid,taskTable,earliestHour,latestHour, maxDailyHours)
% Function Call
% [statusGrid, labeledGrid, unscheduledLog] = optimize_study_blocks(statusGrid,labeledGrid, taskTable,earliestHour,latestHour,maxDailyHours);
% Input Arguments
% statusGrid,labeledGrid,taskTable,earliestHour,latestHour, maxDailyHours
% Output Arguments
% statusGrid, labeledGrid, unscheduledLog
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

% Verify that grid dimensions are as expected
if ~isequal(size(statusGrid), [48,7])
    error('statusGrid must be a 48x7 matrix');
end

if earliestHour < 0 || latestHour > 24 || earliestHour >= latestHour
    error('Invaild hour bounds entered, please ensure that earliest and latest hours are within 0-24 and that the earliest hour is less than the latest.');
end

if maxDailyHours <= 0 || maxDailyHours > (latestHour-earliestHour)
    error('Invalid maxDailyHours: must be positive and within study hours.');
end

% Convert decimal hours to row indices
startRow = round(earliestHour*2)+1;
endRow = round(latestHour*2);
maxDailySlots = round(maxDailyHours*2);

% Sort tasks in descending order based on weight
taskTable = sortrows(taskTable,'Weight','descend');
numTasks = height(taskTable);
unscheduledLog = strings(0,1);

% Process each task find best study time
for t = 1:numTasks
    taskName = string(taskTable.Name(t));
    slotsLeft = round(taskTable.HoursNeeded(t)*2);
    dueDate = taskTable.DueDay(t);

    % Study cap check
    for pass = 1:2
        if slotsLeft <= 0
            break;
        end

        if pass == 1 
            dailySlotLimit = maxDailySlots;
        else
            dailySlotLimit = endRow - startRow + 1;
        end

        % Search through Monday to due date
        for d = 1:dueDate
            if slotsLeft <= 0 
                break;
            end

            % Scan through reasonable half-hours
            for r = startRow:endRow

                slotsPlacedToday = sum(statusGrid(startRow:endRow, d) == 2);

                if slotsLeft <= 0 || slotsPlacedToday >= dailySlotLimit
                    break;
                end

                % Check availability 
                if statusGrid(r,d) == 0
                    if slotsLeft >= 2 && (slotsPlacedToday +2) <= dailySlotLimit && r < endRow && statusGrid(r+1,d) == 0
                        statusGrid(r:r+1, d) = 2;
                        labeledGrid(r:r+1,d) = "STUDY: " + taskName;
                        slotsLeft = slotsLeft-2;
                    else

                        statusGrid(r,d) = 2;
                        labeledGrid(r,d) = "STUDY: " + taskName;
                        slotsLeft = slotsLeft-1;
                    end 
                end
            end
        end
    end

    % Store excess events in unscheduled log
    if slotsLeft > 0
        unscheduledLog(end+1,1) = sprintf("%s: %.1f hr(s) could not fit before Day %d.", taskName, slotsLeft*0.5,dueDate);
    end
end 
end