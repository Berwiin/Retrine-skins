# Search harness

    THEOS=$HOME/theos HARNESS_BUILD_DIR=/tmp/<dir> SHOTS=<dir> ./check.sh

Spotify's Browse page (the Search tab before anything is typed) mocked for `Redesigned/Search/SearchSections.x`: a
self-sizing compositional list (`BrowsePage.ContentScrollView`) of `Element_List.CollectionViewCell` cells whose content
view is a subclass named for the BrowseStructure's, the shape `trees/clean/search/01.txt` and the file's own comment give:
two watch feed carousels, each its own section with 16pt and 24pt after it, then 21 category cards two to a row with
16pt under the last row, the list inset 120pt under Spotify's header and 100pt over the tab bar. The page's layout pass
calls `SGRSearchCloseGap` as `SearchPage.x` does; `SearchPage.x` itself (the header) is not built.

With both collapse switches at their default, it requires the first card at the top of the list's inset, the last row
16pt over the content's end when scrolled as far as the list goes, no layout pass of the list while it sits there, and
the first card back at the top. `search-top.png` and `search-end.png` are written before the checks.

What it does not cover: Spotify's own list class and layout, which come from static reading and a recorded tree rather
than the running app.

## Results

    THEOS=$HOME/theos bash result-color.sh
    THEOS=$HOME/theos bash result-rows.sh

`Redesigned/Search/SearchResultColor.x` built for Mac Catalyst and run as command-line checks, no simulator, against
`result-mocks.h`: the Kit's tokens, a palette that answers when the test says, and the search page as a container
holding the header controller's view (Spotify's scrim and field in it) and the results page 160pt down.
`result-color.m` checks the wash: one cosine-eased gradient across the stretch above the list and the list's own,
the scrim hidden while it shows, late and cancelled palette reads dropped, and everything gone on a new query, another
filter chip, the list leaving the window, recent searches, suggestions alone and no results, an update reaching the
top result's item or section after its row was recycled off screen (judged without asking the list for its counts),
and a replacing result's cover taken away before its color was read; and that the wash never
reads lighter than the palette's field for dark, white, yellow and blue covers. `result-rows.m` checks the top result's
card (frame, radius, solid fill, bold title, SGRSecondary lines held to AA, AAA under Increase Contrast), that a row
that stops being the top through typing, reuse or reconfiguring keeps nothing of it, that a banner ahead of the results
is passed over, the covers' radius with an artist's circle kept, and the suggestions' ink and hairline.

Not covered: Spotify's real search views (identifiers from static reading and earlier phone sessions), animation (the
checks run with no window, so nothing fades), and Reduce Motion.
