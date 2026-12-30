import Testing

struct SitePageTests {
    /// The addresses of the website. A version in the App Store keeps asking for them, so they may never go away.
    @Test func thePagesLieWhereTheWebsiteHasThem() {
        #expect(SitePage.support.url(isCzech: false).absoluteString == "https://weatherfrog.sebthe.dev/support/")
        #expect(SitePage.support.url(isCzech: true).absoluteString == "https://weatherfrog.sebthe.dev/cs/support/")
        #expect(SitePage.privacy.url(isCzech: false).absoluteString == "https://weatherfrog.sebthe.dev/privacy/")
        #expect(SitePage.privacy.url(isCzech: true).absoluteString == "https://weatherfrog.sebthe.dev/cs/privacy/")
    }
}
