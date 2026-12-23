/// The colors months have before the person picks their own.
public enum MonthColors {
    /// Soft shades, January first, all light enough for ink text.
    private static let defaults = [
        "#D6E6F5", "#F2B8C6", "#CFE5B8", "#D9CCF5", "#D7E27A", "#FBE7B5",
        "#F4A58A", "#F6C56F", "#E6DAC6", "#F7B27A", "#CDBFA6", "#BFE0D8",
    ]

    /// - Parameter month: 1 (January) through 12 (December).
    /// - Returns: "#RRGGBB".
    public static func defaultHex(forMonth month: Int) -> String {
        defaults[month - 1]
    }
}
