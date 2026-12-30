/// Whether an app calls itself a game, going by its Info.plist. Launchers such as Steam do not.
/// Apps without a window of their own, such as helpers in the menu bar, do not count.
public func isGame(_ info: [String: Any]) -> Bool {
    if info["LSUIElement"] as? Bool == true { return false }
    let category = info["LSApplicationCategoryType"] as? String ?? ""
    return category.hasPrefix("public.app-category.") && category.hasSuffix("games")
        || info["LSSupportsGameMode"] as? Bool == true || info["GCSupportsGameMode"] as? Bool == true
}
