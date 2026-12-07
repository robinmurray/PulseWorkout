//
//  BGTaskManager.swift
//  PulseWorkout Watch App
//
//  Created by Robin Murray on 29/11/2026.
//

import Foundation
import BackgroundTasks

/// Generic class to manage background tasks that fetch all records fromeither iCloud or Strava
/// Only built with iOS
class BGTaskManager: ObservableObject {
    
    let logger = ComponentLogger("BGTaskManager")
    
    var taskIdentifier: String
    var userDefaultsKey: String
    var pageSize: Int
    var delaySeconds: Double
    
    @Published var bgFetchParameters: BGFetchParameters
    
    init(taskIdentifier: String, userDefaultsKey: String, pageSize: Int, delaySeconds: Double) {
        self.taskIdentifier = taskIdentifier
        self.userDefaultsKey = userDefaultsKey
        self.pageSize = pageSize
        self.delaySeconds = delaySeconds
        self.bgFetchParameters = BGFetchParameters(userDefaultsKey: userDefaultsKey,
                                                   pageSize: pageSize,
                                                   delaySeconds: delaySeconds)
        // read persisted previous version if available
        // This will be last competed run, or an in-process run
        self.bgFetchParameters.read()
        
    }
    
    /// Register background task - called early in app initialisation
    func register() {
        
        logger.info("Registering BG Processing Task: \(taskIdentifier)")
        
        // register background tasks that may be called.
        let BGTaskRegistrationResult =
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier,
                                        using: nil) { task in
            
            self.bgTask(completion: task.setTaskCompleted, task: task)
            
        }
        logger.info("BG Processing Task registration status \(BGTaskRegistrationResult)")
        
        
        // If device has been reset, check if persisted state says in progress,
        // but not in scheduled queue
        // If so, submit a continuation task
        if bgFetchParameters.isInProgress() {
            BGTaskScheduler.shared.getPendingTaskRequests { requests in
                let isScheduled = requests.contains {
                    $0.identifier == self.taskIdentifier
                }

                if !isScheduled {
                    self.submitContinuationTask()
                }
            }
        }
    }

    
    
    /// Called on failure of a page task
    /// Submits a task to retry if not cancelled or hit retry limit
    func pageReadFailCompletion(completion: @escaping (Bool) -> Void) -> Void {

        DispatchQueue.main.async {
            completion(false)
            
            let retry = self.bgFetchParameters.pageReadFailed()
            
            if retry {
                self.submitContinuationTask()
            }
        }
    }
    
    /// Called if page read is successful
    /// Submits a task for next page if not cancelled or not finished
    func pageReadSuccessCompletion(recordCount: Int, earliestRecord: Date?, completion: @escaping (Bool) -> Void) -> Void {
        
        DispatchQueue.main.async {
            completion(true)
            
            let readNext = self.bgFetchParameters.pageReadSuccess(recordCount: recordCount,
                                                                  earliestRecord: earliestRecord)
            
            if readNext {
                self.submitContinuationTask()
            } else {
                if self.bgFetchParameters.cancelled {
                    self.logger.info("Task cancelled: \(self.taskIdentifier)")
                } else {
                    self.logger.info("Task completed: \(self.taskIdentifier)")
                }

            }
        }
    }
    
    
    /// Background task registered to complete full refresh of records from Strava.
    /// Each task run fetches a page and then submits a continuation task to do next page
    /// Ongoing status managed in stravaRefreshParameters
    func bgTask(completion: @escaping (Bool) -> Void = {_ in}, task: BGTask? = nil) {
        
        bgFetchParameters.read()
        logger.info("Running task: \(taskIdentifier) with parameters: \(bgFetchParameters)")

        if let task = task as? BGProcessingTask {
            logger.info("Task is BGProcessingTask")
            // Check the expiration handler to confirm job completion.
            task.expirationHandler = {
                self.logger.info("Task expired")
                self.pageReadFailCompletion(completion: completion)
            }
        }

        let saveStravaActvities: ([StravaActivity]) -> Void = {stravaActivities in
            
            let recordCount = stravaActivities.count
            let earliestRecord: Date? = stravaActivities.map( {$0.startDate ?? Date.now} ).min()

            SaveStravaActivitiesToCK(stravaActivities: stravaActivities,
                                     completionHandler: { self.pageReadSuccessCompletion(recordCount: recordCount,
                                                                                         earliestRecord: earliestRecord,
                                                                                         completion: completion) },
                                     failureCompletionHandler: {
                self.logger.info("BGProcessingTask Strava Page Failed")
                self.pageReadFailCompletion(completion: completion)
            }).execute()
                  
        }
        
        logger.info("Fetching records with start Date \(bgFetchParameters.pageStartDate, default: "None")")
        
        StravaFetchActivities(page: 1,
                              perPage: bgFetchParameters.pageSize,
                              before: bgFetchParameters.pageStartDate,
                              completionHandler: saveStravaActvities,
                              failureCompletionHandler: {
            self.logger.info("BGProcessingTask Strava Page Failed")
            self.pageReadFailCompletion(completion: completion)
        }).execute()
        
        
    }

    
    /// Submit a new refresh task
    /// Initialises a new set of fetch parameters then submits a page refresh/fetch background task
    func submitNewTask(from: Date?) {
        
        DispatchQueue.main.async {
            if self.bgFetchParameters.isInProgress() {
                self.logger.info("Can't submit request, background processing already active for : \(self.taskIdentifier)")
                return
            }

            self.bgFetchParameters.new(pageStartDate: nil,
                                       earliestFetchDate: from)
            
            self.bgFetchParameters.submitted()
            
            // Call initial run of task - will run immediately
            self.bgTask()
            
        }
    }
    
    
    /// Submits a continuation task
    func submitContinuationTask() {
        
        DispatchQueue.main.async {
            if !self.bgFetchParameters.isInProgress() {
                self.logger.info("Task not active, resubmitting : \(self.taskIdentifier)")
                self.bgFetchParameters.resume()
            }
            
            let _ = self.submitPageTask(earliestBeginDate: Date.now.addingTimeInterval(self.bgFetchParameters.delay))
        }
    }
    
    
    /// Attempt to submit task to refresh a page a using parameters in
    /// bgFetchParameters
    /// return true if successful, false otherwise
    func submitPageTask(earliestBeginDate: Date = Date.now) -> Bool {
                
        let request = BGProcessingTaskRequest(
            identifier: taskIdentifier)

        request.earliestBeginDate = earliestBeginDate
        request.requiresExternalPower = false
        request.requiresNetworkConnectivity = true
        
        logger.info("Submitting background task \(taskIdentifier)")
        
        do {
            try BGTaskScheduler.shared.submit(request)
            logger.info("Successfully submitted background task with parameters \(bgFetchParameters)")
            return true

        } catch {
            logger.error("Failed to submit background task: \(error.localizedDescription)")
            DispatchQueue.main.async {
                self.bgFetchParameters.failed()
            }
            return false
        }
        
    }

    
    
}



class BGStatsRebuildManager: BGTaskManager {
 
    /// Background task registered to complete full statistics rebuild
    /// Each task run fetches a page and then submits a continuation task to do next page
    /// Ongoing status managed in bgFetchParameters
    override func bgTask(completion: @escaping (Bool) -> Void = {_ in}, task: BGTask? = nil) {
               
        
        bgFetchParameters.read()
        logger.info("Running task: \(taskIdentifier) with parameters: \(bgFetchParameters)")

        logger.info("Fetching records with start Date \(bgFetchParameters.pageStartDate, default: "None")")
        CKActivityQueryOperation(startDate: bgFetchParameters.pageStartDate,
                                 blockCompletionFunction :
                                    {ckRecords in
            StatisticsManager.shared.addActivitiesToStats(ckRecordList: ckRecords)

            let recordCount = ckRecords.count
            let earliestRecord: Date? = ckRecords.map( {ActivityRecord(fromCKRecord:$0, fetchtrackData: false).startDateLocal} ).min()
            
            self.pageReadSuccessCompletion(recordCount: recordCount,
                                           earliestRecord: earliestRecord,
                                           completion: completion)
            },
                                 failureCompletionFunction: {
            self.logger.info("BGProcessingTask Stats Page Rebuild Failed")
            self.pageReadFailCompletion(completion: completion)
        },
                                 resultsLimit: bgFetchParameters.pageSize,
                                 qualityOfService: .userInitiated).execute()
        
    }

    
}
