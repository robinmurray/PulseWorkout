//
//  SaveStravaActivitiesToCK.swift
//  PulseWorkout Phone App
//
//  Created by Robin Murray on 24/11/2026.
//

import Foundation



class SaveStravaActivitiesToCK: NSObject {

    var stravaActivities: [StravaActivity]
    var completionHandler: () -> Void
    var failureCompletionHandler: () -> Void
    var recordIndex: Int = 0
    var maxStravaFetchDate: Int
    let logger = ComponentLogger("SaveStravaActivitiesToCK")
    
    
    init(stravaActivities: [StravaActivity],
         completionHandler: @escaping () -> Void,
         failureCompletionHandler: @escaping () -> Void = { }) {
        
        self.stravaActivities = stravaActivities
        self.completionHandler = completionHandler
        self.failureCompletionHandler = failureCompletionHandler
        
        self.maxStravaFetchDate = UserDefaults.standard.integer(forKey: "stravaFetchDate")
    }
    
    func execute() {
        // Date to set to if successful...
        let maxStravaDate = stravaActivities.map( {$0.startDate?.timeIntervalSince1970 ?? Double(self.maxStravaFetchDate)} ).max()
        maxStravaFetchDate = max(Int(maxStravaDate ?? Double(maxStravaFetchDate)), maxStravaFetchDate)
        
        processRecordIndex()
    }
    
    func processRecordIndex() -> Void {

        if recordIndex >= stravaActivities.count {
            // Have finished processing the page
            UserDefaults.standard.set(maxStravaFetchDate, forKey: "stravaFetchDate")
            UserDefaults.standard.set(0, forKey: "stravaFetchDateOffset")
            completionHandler()
            return
        }
        let stravaId = stravaActivities[recordIndex].id!
        let stravaName = stravaActivities[recordIndex].name ?? String(stravaId)
        
        logger.info("processing stravaID \(stravaId) : \(stravaName)")

        CKQueryForStravaIdOperation(
            stravaId: stravaId,
            completionFunction: {
                ckRecords in
                if ckRecords.count == 0 {
                    self.logger.info("stravaID NOT found - saving")
                    self.fetchAndSave()
                }
                else {
                    self.logger.info("stravaID found - not updating")
                    self.recordIndex += 1
                    self.processRecordIndex()
                }
            },
            failureCompletionFunction: self.failureCompletionHandler)
        .execute()
        
    }
    
    
    func fetchAndSave() -> Void {

        let stravaId = stravaActivities[recordIndex].id!
        
        StravaFetchFullActivity(
            stravaActivityId: stravaId,
            completionHandler: {
                activityRecord in

                /// Save or update the record in main thread to avoid race conditions
                DispatchQueue.main.async {
                    activityRecord.save()
                }
                
                self.recordIndex += 1
                self.processRecordIndex()

            },
            failureCompletionHandler: failureCompletionHandler
        ).execute()
    }
        
}

