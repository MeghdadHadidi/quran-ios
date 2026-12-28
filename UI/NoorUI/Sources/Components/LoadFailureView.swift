//
//  LoadFailureView.swift
//
//
//  Created by Claude on 2026-12-27.
//

import Localization
import SwiftUI

/// Fills the place of content that couldn't be loaded with a message and a button to try again.
public struct LoadFailureView: View {
    // MARK: Lifecycle

    public init(retry: @escaping () -> Void) {
        self.retry = retry
    }

    // MARK: Public

    public var body: some View {
        VStack {
            Text(l("error.message.general"))
                .multilineTextAlignment(.center)
                .padding(.bottom)
            Button(l("button.retry"), action: retry)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Private

    private let retry: () -> Void
}

#Preview {
    LoadFailureView(retry: {})
}
