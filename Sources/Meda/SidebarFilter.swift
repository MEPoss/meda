import Foundation

enum SidebarFilter: Hashable {
    case all, withoutPlace, edited, day(Date?)
}
