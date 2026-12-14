import DayliCore

/// The gentle nudge shown on an empty Gratitude page.
enum GratitudePrompts {
    private static let prompts = [
        "Who made this month a little easier?",
        "What small thing are you glad you noticed?",
        "What went better than you expected?",
        "Which ordinary moment would you like to keep?",
        "What is something you have now that you once hoped for?",
        "Who are you thankful to have in your life?",
        "What did your body let you do this month?",
        "What made you laugh lately?",
        "Which place felt like home this month?",
        "What are you glad is behind you?",
        "What is good in your life right now?",
        "What do you want to remember about this month?",
    ]

    /// The same month always shows the same prompt, on every device, and
    /// consecutive months differ. Tap the pencil to start writing.
    static func prompt(for month: MonthKey) -> String {
        let index = (month.year * 12 + month.month) % prompts.count
        return prompts[index] + "\nTap the pencil to start."
    }
}
