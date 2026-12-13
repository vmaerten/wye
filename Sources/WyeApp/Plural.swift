/// `0 règle`, `2 règles`: French keeps 0 and 1 singular.
func plural(_ count: Int, _ one: String, _ many: String? = nil) -> String {
    "\(count) \(count <= 1 ? one : many ?? one + "s")"
}
