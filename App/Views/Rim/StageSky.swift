import SwiftUI

/// The sky of a page, behind its sheet.
struct StageSky: View {
    let fields: [SkyField]
    let stage: Stage

    var body: some View {
        let motion = Motion(stage: stage)
        SkyView(fields: fields, ratio: stage.sky.height / stage.rim)
            .frame(width: stage.sky.width, height: stage.sky.height)
            .follows { motion.sky($0) }
            .padding(stage.sides.outward)
    }
}

extension PageSides {
    init(_ insets: EdgeInsets) {
        self.init(leading: insets.leading, trailing: insets.trailing)
    }

    /// Keeps the room free beside a page.
    var inward: EdgeInsets { EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing) }
    /// Lets what lies on a page go on under it, without making the page wider.
    var outward: EdgeInsets { EdgeInsets(top: 0, leading: -leading, bottom: 0, trailing: -trailing) }
}
