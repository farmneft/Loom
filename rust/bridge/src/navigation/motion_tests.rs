use super::*;

/// The inputs of a push, with what `NavigationController.push` gives when nothing is asked.
#[derive(Clone, Copy)]
struct Push {
    animated: bool,
    depth: isize,
    clears: bool,
    shows_default: bool,
    immediate: bool,
    always: bool,
    primary: bool,
    main: bool,
}

const PUSH: Push = Push {
    animated: true,
    depth: 3,
    clears: false,
    shows_default: false,
    immediate: false,
    always: false,
    primary: false,
    main: true,
};

impl Push {
    fn plan(self) -> Stack {
        push(
            self.animated,
            self.depth,
            self.clears,
            self.shows_default,
            self.immediate,
            self.always,
            self.primary,
            self.main,
        )
    }
}

#[test]
fn a_push_keeps_the_stack_unless_it_is_cleared_or_opens_a_primary_screen() {
    assert!(!PUSH.plan().replace);
    assert!(
        Push {
            clears: true,
            ..PUSH
        }
        .plan()
        .replace
    );
    assert!(
        Push {
            primary: true,
            ..PUSH
        }
        .plan()
        .replace
    );
    assert!(
        !Push {
            depth: 2,
            shows_default: true,
            immediate: true,
            ..PUSH
        }
        .plan()
        .replace
    );
}

#[test]
fn replacing_the_stack_slides_only_when_a_screen_is_left() {
    for (row, (input, slides)) in [
        (PUSH, true),
        (
            Push {
                animated: false,
                ..PUSH
            },
            false,
        ),
        (Push { depth: 0, ..PUSH }, false),
        (Push { depth: 2, ..PUSH }, true),
        (
            Push {
                depth: 2,
                clears: true,
                ..PUSH
            },
            false,
        ),
        (
            Push {
                depth: 2,
                always: true,
                primary: true,
                ..PUSH
            },
            true,
        ),
        (
            Push {
                clears: true,
                immediate: true,
                ..PUSH
            },
            false,
        ),
        (
            Push {
                clears: true,
                immediate: true,
                main: false,
                ..PUSH
            },
            true,
        ),
        (
            Push {
                shows_default: true,
                ..PUSH
            },
            true,
        ),
        (
            Push {
                clears: true,
                shows_default: true,
                always: true,
                ..PUSH
            },
            false,
        ),
        (
            Push {
                clears: true,
                shows_default: true,
                main: false,
                ..PUSH
            },
            true,
        ),
    ]
    .into_iter()
    .enumerate()
    {
        assert_eq!(input.plan().animate, slides, "row {row}");
    }
}

/// The host asks with whether a style is asked at all, and whether it is a push.
fn turn(
    motion: bool,
    push: bool,
    attached: bool,
    swiping: bool,
    leaves: bool,
    keep_left: f64,
) -> Stack {
    change(attached, motion, push, swiping, leaves, keep_left)
}

#[test]
fn a_screen_without_a_window_changes_at_once() {
    assert!(turn(true, true, true, false, false, 0.).animate);
    assert!(turn(true, false, true, false, false, 0.).animate);
    assert!(!turn(true, true, false, false, false, 0.).animate);
    assert!(!turn(false, false, true, false, false, 0.).animate);
}

#[test]
fn a_live_swipe_stops_for_a_push_and_an_immediate_change() {
    assert!(!turn(true, true, true, false, false, 0.).abort);
    assert!(turn(true, true, true, true, false, 0.).abort);
    assert!(!turn(true, false, true, true, false, 0.).abort);
    assert!(turn(false, false, true, false, false, 0.).abort);
    assert!(!turn(false, false, false, true, false, 0.).abort);
}

#[test]
fn a_screen_that_keeps_a_column_or_is_shown_once_leaves_the_stack() {
    assert!(!turn(true, true, true, false, false, 0.).remove);
    assert!(turn(true, true, true, false, true, 0.).remove);
    assert!(turn(false, false, false, false, false, 1.).remove);
}

#[test]
fn a_previous_screen_stays_only_beside_the_new_one() {
    // 0 releases, 1 detaches, 2 stays; 3 asks the host for the column of the previous screen.
    let step =
        |in_stack, animated, left, previous| match departure(in_stack, animated, left, 0., false) {
            3 => departure(in_stack, animated, left, previous, true),
            answer => answer,
        };
    assert_eq!(step(false, true, 300., 0.), 0);
    assert_eq!(step(true, true, 0., 0.), 1);
    assert_eq!(step(true, false, 300., 0.), 1);
    assert_eq!(step(true, true, 300., 300.), 1);
    assert_eq!(step(true, true, 300., 0.), 2);
}

#[test]
fn returning_to_a_screen_of_the_stack() {
    const ROOT: isize = -2;
    const STAY: isize = -1;
    let index = |index: Option<isize>, depth, at_root| {
        target(
            false,
            false,
            index.unwrap_or(0),
            index.is_some(),
            depth,
            false,
            at_root,
        )
    };
    assert_eq!(index(Some(1), 3, false), 1);
    assert_eq!(index(Some(0), 3, false), 0);
    assert_eq!(index(Some(3), 3, false), STAY);
    assert_eq!(index(None, 3, false), STAY);
    assert_eq!(index(Some(-1), 3, false), ROOT);
    assert_eq!(index(Some(-1), 3, true), STAY);
    assert_eq!(index(Some(0), 1, false), STAY);
    assert_eq!(target(false, true, 0, false, 3, false, false), ROOT);
    assert_eq!(target(false, true, 0, false, 1, true, false), ROOT);
    assert_eq!(target(false, true, 0, false, 3, false, true), STAY);
    assert_eq!(target(true, false, 0, false, 3, false, true), ROOT);
    assert_eq!(target(true, false, 0, false, 3, true, false), STAY);
    assert_eq!(target(true, false, 0, false, 1, false, false), STAY);
}

#[test]
fn removing_one_screen() {
    // 0 ignores, 1 removes, 2 returns to the root, 3 removes and shows the previous screen.
    let remove = |index: Option<isize>, depth, root, opens| {
        removal(root, index.unwrap_or(0), index.is_some(), depth, opens)
    };
    assert_eq!(remove(None, 3, false, true), 0);
    assert_eq!(remove(Some(0), 3, true, true), 0);
    assert_eq!(remove(Some(2), 3, false, true), 3);
    assert_eq!(remove(Some(2), 3, false, false), 1);
    assert_eq!(remove(Some(1), 3, false, true), 1);
    assert_eq!(remove(Some(0), 1, false, true), 2);
    assert_eq!(remove(Some(0), 1, false, false), 1);
}

#[derive(Clone, Copy, PartialEq)]
enum Mode {
    Load,
    Update,
    Resize,
    Show,
    Swipe,
    Tied,
}

#[derive(Clone, Copy, Default)]
struct Traits {
    behind: bool,
    absorbs: bool,
}

/// A stage of 900×600 under a host 1000 wide with a header inset of 40 and an overflow of 6, and a
/// page with margins 10, 8, 12, 14 that keeps a column of 300 and has a bar 50 high.
fn placed(mode: Mode, traits: Traits, reserve: f64, full: bool) -> ([f64; 4], f64, f64) {
    let frame = Layout {
        width: 900.,
        height: 600.,
        host: 1000.,
        inset: 40.,
        overflow: 6.,
        left: 10.,
        top: 8.,
        right: 12.,
        bottom: 14.,
        requested: 300.,
        reserve,
        bar: 50.,
        behind: traits.behind,
        absorbs: traits.absorbs,
        full,
        resize: mode == Mode::Resize,
        show: mode == Mode::Show,
        swipe: mode == Mode::Swipe,
        update: mode == Mode::Update,
        tied: mode == Mode::Tied,
    }
    .frame();
    let rect = frame.rect;
    (
        [rect.x, rect.y, rect.width, rect.height],
        frame.offset,
        frame.keep,
    )
}

#[test]
fn each_mode_places_the_page() {
    let rect = |mode, full| placed(mode, Traits::default(), 5., full).0;
    assert_eq!(rect(Mode::Load, false), [10., 48., 878., 538.]);
    assert_eq!(rect(Mode::Update, false), [10., 53., 878., 533.]);
    assert_eq!(rect(Mode::Resize, false), [310., 53., 578., 538.]);
    assert_eq!(rect(Mode::Show, false), [310., 53., 578., 533.]);
    assert_eq!(rect(Mode::Swipe, false), [10., 48., 878., 538.]);
    assert_eq!(rect(Mode::Swipe, true), [-990., 48., 878., 538.]);
    assert_eq!(rect(Mode::Tied, false), [0., 90., 900., 510.]);
    assert_eq!(placed(Mode::Show, Traits::default(), 0., false).2, 300.);
    assert_eq!(placed(Mode::Update, Traits::default(), 0., false).2, 0.);
}

#[test]
fn a_page_can_reach_behind_the_headers_or_take_their_overflow() {
    let load = |traits| placed(Mode::Load, traits, 0., false);
    assert_eq!(load(Traits::default()).1, 6.);
    let absorbing = load(Traits {
        absorbs: true,
        ..Traits::default()
    });
    assert_eq!((absorbing.0[1], absorbing.1), (54., 0.));
    let behind = load(Traits {
        absorbs: true,
        behind: true,
    });
    assert_eq!((behind.0[1], behind.1), (8., 46.));
}
