//
//  StravaRefreshProgressView.swift
//  PulseWorkout Phone App
//
//  Created by Robin Murray on 06/10/2026.
//

import SwiftUI


struct BGStatsRebuildProgresssView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var bgTaskManager: BGTaskManager
    @ObservedObject var refreshParameters: BGFetchParameters

    init(bgTaskManager: BGTaskManager) {
        self.bgTaskManager = bgTaskManager
        self.refreshParameters = bgTaskManager.bgFetchParameters
    }
    
    
    var body: some View {
        VStack{
            HStack{
                Image(systemName: "chart.line.text.clipboard.fill")
                if refreshParameters.inProgress {
                    Text("Status")
                } else {
                    Text("Last recalculation results")
                }
                Spacer()
                
                BGFetchCancelResumeView(bgTaskManager: bgTaskManager)

            }
            
            Divider()
            
            BGFetchProgressView(refreshParameters: refreshParameters)

        }.padding()
    }
}


struct BGStravaFetchProgresssView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var bgTaskManager: BGTaskManager
    @ObservedObject var refreshParameters: BGFetchParameters
    
    init(bgTaskManager: BGTaskManager) {
        self.bgTaskManager = bgTaskManager
        self.refreshParameters = bgTaskManager.bgFetchParameters
    }
    
    
    var body: some View {
        VStack{
            HStack{
                Image("StravaIcon").resizable().frame(width: 25, height: 25)
                     .padding(.leading, 5)
                VStack{
                    Spacer()
                    if refreshParameters.inProgress {
                        Text("Strava fetch").foregroundColor(Color("StravaColor"))
                    } else {
                        Text("Last fetch results")
                    }
                    Spacer()
                }

                Spacer()

                BGFetchCancelResumeView(bgTaskManager: bgTaskManager)

            }
            
            Divider().padding(.vertical, 5)
            
            BGFetchProgressView(refreshParameters: refreshParameters)

            Divider().padding(.vertical, 5)
            
        }.padding(.horizontal).padding(.bottom).padding(.top, 5)
    }
}


struct BGFetchCancelResumeView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var bgTaskManager: BGTaskManager
    @ObservedObject var refreshParameters: BGFetchParameters
    
    init(bgTaskManager: BGTaskManager) {
        self.bgTaskManager = bgTaskManager
        self.refreshParameters = bgTaskManager.bgFetchParameters
    }

    var body: some View {
        
        if refreshParameters.inProgress {
            VStack {
                Spacer()
                Button {
                    refreshParameters.cancelRequest()
                    dismiss()
                } label: {
                    HStack {
                        Text("Cancel")
                        Image(systemName: "stop.circle").resizable().frame(width: 25, height: 25)
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(BorderlessButtonStyle())
                Spacer()
            }
        }
        
        if refreshParameters.cancelled {

            VStack {
                Spacer()
                Button {
                    bgTaskManager.submitContinuationTask()
                    dismiss()
                } label: {
                    HStack {
                        Text("Resume")
                        Image(systemName: "play.circle").resizable().frame(width: 25, height: 25)
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(BorderlessButtonStyle())
                Spacer()
            }
        }
    }
}


struct BGFetchProgressView: View {

    @ObservedObject var refreshParameters: BGFetchParameters
    let dateStyle = Date.FormatStyle
        .dateTime
            .day(.twoDigits)
            .month(.twoDigits)
            .year(.twoDigits)
            .hour(.twoDigits(amPM: .omitted))
            .minute(.twoDigits)
            .locale(Locale(identifier: "en_GB"))
    
    init(refreshParameters: BGFetchParameters) {
        self.refreshParameters = refreshParameters
    }
    
    var body: some View {
        
        VStack {

            HStack {
                if let submitDate = refreshParameters.submitDate {
                    Text("Submitted: ")
                    Spacer()
                    Text(submitDate.formatted(dateStyle))
                    
                }
            }
            .font(.footnote).foregroundColor(.gray)
            
            HStack {
                if let earliestFetchDate = refreshParameters.earliestFetchDate {
                    Text("Fetch back to: ")
                    Spacer()
                    Text(earliestFetchDate.formatted(dateStyle))

                }
            }
            .font(.footnote).foregroundColor(.gray)

            
            HStack {
                Text("Records Completed:")
                Spacer()
                Text("\(refreshParameters.recordsCompleted)")
                    
            }
            .font(.footnote).foregroundColor(.gray)
            
            HStack {
                if refreshParameters.inProgress {
                    Text("Current page:")
                } else {
                    Text("Final page:")
                        
                }
                Spacer()
                
                if let pageStartDate = refreshParameters.pageStartDate {
                    Text(pageStartDate.formatted(dateStyle))
                } else {
                    Image(systemName: "nosign")
                }

            }
            .font(.footnote).foregroundColor(.gray)
            
            if refreshParameters.totalRetries > 0 {
                if refreshParameters.inProgress {
                    HStack {
                        Text("Retries on current page:")
                        Spacer()
                        Text("\(refreshParameters.retryCount)")
                    }
                    .font(.footnote).foregroundColor(.gray)
     
                }

                HStack {
                    Text("Total retries:")
                    Spacer()
                    Text("\(refreshParameters.totalRetries)")
                }
                .font(.footnote).foregroundColor(.gray)

                HStack {
                    Text("Highest retries on a page:")
                    Spacer()
                    Text("\(refreshParameters.highestRetryCount)")
                }
                .font(.footnote).foregroundColor(.gray)

            }

            HStack {
                if let completeDate = refreshParameters.completeDate {
                    Text("Completion")
                    Spacer()
                    Text("\(completeDate.formatted(dateStyle))")
                        .font(.footnote).foregroundColor(.gray)
                }

            }
            
            
            if refreshParameters.cancelled {
                HStack {
                    if let cancelledDate = refreshParameters.cancelledDate {
                        Text("Cancelled at:")
                            .font(.footnote).foregroundColor(.gray)
                        Spacer()
                        Text(cancelledDate.formatted(dateStyle))
                            .font(.footnote).foregroundColor(.gray)

                    }
                }
            }
        }
    }
}


#Preview {
    let refreshParameters = BGFetchParameters(userDefaultsKey: "stravaRefreshParameters", pageSize: 10, delaySeconds: 0)

    BGFetchProgressView(refreshParameters: refreshParameters)

}

