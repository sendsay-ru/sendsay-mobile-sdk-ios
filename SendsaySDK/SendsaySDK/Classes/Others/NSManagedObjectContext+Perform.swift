//
//  NSManagedObjectContext+Perform.swift
//  SendsaySDK
//
//  Created by Dominik Hadl on 22/08/2018.
//  Copyright © 2018 Sendsay. All rights reserved.
//

import Foundation
import CoreData

private struct SynchronousContextAction: @unchecked Sendable {
    let run: () -> Void
}

extension NSManagedObjectContext {
    
//    @available(iOS, deprecated: 15.0, message: "This method is intended for older versions of iOS")
    func performActionAndWait<T>(_ work: () throws -> T) rethrows -> T {
        try performActionAndWaitHelper(work, rescue: { throw $0 })
    }

    /// Helper function for convincing the type checker that
    /// the rethrows invariant holds for performAndWait.
    private func performActionAndWaitHelper<T>(
        _ work: () throws -> T,
        rescue: (Error) throws -> T
    ) rethrows -> T {
        let result: Swift.Result<T, Error> = withoutActuallyEscaping(work) { work in
            var result: Swift.Result<T, Error>?
            // The context finishes executing the action before performAndWait returns.
            let action = SynchronousContextAction(run: {
                result = Swift.Result(catching: work)
            })
            performAndWait { action.run() }
            return result!
        }

        switch result {
        case .success(let value):
            return value
        case .failure(let error):
            return try rescue(error)
        }
    }
}
