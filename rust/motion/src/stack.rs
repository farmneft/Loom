use crate::pages::{Page, PageMetrics, ScreenNavigation, StageGeometry, Staging, Turn};
use std::collections::VecDeque;

const REMEMBERED_TURNS: usize = 64;

#[repr(u8)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum Style {
    Push,
    Pop,
    #[default]
    None,
}

impl From<u8> for Style {
    fn from(value: u8) -> Self {
        match value {
            0 => Self::Push,
            1 => Self::Pop,
            _ => Self::None,
        }
    }
}

#[derive(Clone, Copy, Debug, Default)]
pub struct Push {
    pub requested: Option<Style>,
    pub animated: bool,
    pub clears: bool,
    pub shows_default: bool,
    pub immediate: bool,
    pub always: bool,
    pub primary: bool,
    pub main: bool,
}

#[derive(Clone, Copy, Debug)]
pub enum Command {
    Root(u64),
    Insert(u64, isize),
    Drop(u64),
    Clear,
    Lock(bool),
    Push(u64, u64, Push),
    Back { style: Style, animated: bool, default_empty: u64, main: bool, always: bool, forced: bool },
    Index { index: Option<isize>, empty: u64 },
    Empty { empty: u64, animated: bool },
    Close { empty: u64, animated: bool },
    Remove { screen: u64, empty: u64, up_next: bool },
    Through(Option<usize>),
}

#[repr(u8)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum Release {
    #[default]
    Now,
    AfterCommit,
    AfterTransition,
}

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Outcome {
    pub show: u64,
    pub style: Style,
    pub release: Release,
    pub empty_back: bool,
    pub drop_after: u64,
}

#[derive(Clone, Copy, Debug)]
pub struct Showing {
    pub requested: Style,
    pub attached: bool,
    pub swiping: bool,
    pub leaves: bool,
    pub keep_left: f64,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Shown {
    pub style: Style,
    pub aborts_swipe: bool,
    pub removes_previous: bool,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Departure {
    Release,
    Detach,
    Stay,
}

pub struct Stack {
    screens: ScreenNavigation<u64>,
    turns: VecDeque<Turn<u64>>,
    first_turn: u64,
}

impl Stack {
    pub fn new(root: u64) -> Self {
        Self { screens: ScreenNavigation::new(root), turns: VecDeque::new(), first_turn: 1 }
    }

    pub fn screens(&self) -> &[u64] {
        self.screens.screens()
    }

    pub fn displayed(&self) -> u64 {
        self.screens.displayed
    }

    pub fn locked(&self) -> bool {
        self.screens.locked
    }

    fn release(&self, style: Option<Style>) -> Release {
        match style {
            None => Release::Now,
            Some(Style::None) => Release::AfterCommit,
            Some(_) => Release::AfterTransition,
        }
    }

    fn show(&self, show: u64, style: Style) -> Outcome {
        Outcome { show, style, ..Outcome::default() }
    }

    fn to_root(&mut self, empty: u64, animated: bool) -> Outcome {
        if self.screens().first() != Some(&empty) {
            self.screens.insert(empty, 0);
        }
        self.screens.truncate(1);
        Outcome {
            release: self.release(Some(Style::Pop)),
            ..self.show(empty, if animated { Style::Pop } else { Style::None })
        }
    }

    fn target(&mut self, close: bool, to_empty: bool, index: Option<isize>, empty: u64, animated: bool) -> Outcome {
        let depth = self.screens().len() as isize;
        let at_root = self.displayed() == empty;
        let valid = depth > 1 && index.is_some();
        let index = index.unwrap_or(0);
        let root = if close {
            depth > 1 && !self.locked()
        } else if to_empty {
            !at_root
        } else {
            valid && index < 0 && !at_root
        };
        if root {
            return self.to_root(empty, animated);
        }
        if !valid || index < 0 || index >= depth {
            return Outcome::default();
        }
        let screen = self.screens()[index as usize];
        self.screens.truncate(index as usize + 1);
        self.show(screen, Style::None)
    }

    pub fn apply(&mut self, command: Command) -> Outcome {
        match command {
            Command::Root(screen) => {
                if let Some(&root) = self.screens().first()
                    && root != screen
                {
                    self.screens.remove(root);
                }
                self.screens.insert(screen, 0);
                Outcome::default()
            }
            Command::Insert(screen, index) => {
                self.screens.insert(screen, index);
                Outcome::default()
            }
            Command::Drop(screen) => {
                self.screens.remove(screen);
                Outcome::default()
            }
            Command::Clear => {
                self.screens.truncate(0);
                Outcome::default()
            }
            Command::Lock(locked) => {
                self.screens.locked = locked;
                Outcome::default()
            }
            Command::Push(screen, root, push) => {
                let depth = self.screens().len();
                let replaces = push.clears || push.primary;
                let instant = replaces && !push.always && (depth == 2 || (push.main && push.immediate));
                let animate = push.animated && depth > 0 && !(replaces && push.main && push.shows_default) && !instant;
                let style = push.requested.unwrap_or(if animate { Style::Push } else { Style::None });
                if replaces {
                    self.screens.replace(screen, root);
                } else {
                    self.screens.insert(screen, isize::MAX);
                }
                Outcome { release: self.release(Some(style)), ..self.show(screen, style) }
            }
            Command::Back { style, animated, default_empty, main, always, forced } => {
                let Some(previous) = self.screens.previous() else {
                    return Outcome { empty_back: true, ..Outcome::default() };
                };
                let empty = main && previous == default_empty;
                let style = if forced || always || (animated && !empty) { style } else { Style::None };
                self.screens.pop();
                self.show(previous, style)
            }
            Command::Index { index, empty } => self.target(false, false, index, empty, false),
            Command::Empty { empty, animated } => self.target(false, true, None, empty, animated),
            Command::Close { empty, animated } => self.target(true, false, None, empty, animated),
            Command::Remove { screen, empty, up_next } => {
                if screen == empty {
                    return Outcome::default();
                }
                let Some(index) = self.screens().iter().position(|&v| v == screen) else {
                    return Outcome::default();
                };
                let depth = self.screens().len();
                if !up_next || index + 1 != depth {
                    self.screens.remove(screen);
                    Outcome { drop_after: screen, ..Outcome::default() }
                } else if depth < 2 {
                    self.to_root(empty, false)
                } else {
                    let previous = self.screens()[index - 1];
                    Outcome { drop_after: screen, ..self.show(previous, Style::None) }
                }
            }
            Command::Through(found) => {
                let keep = found.unwrap_or(0) + 1;
                self.screens.truncate(keep);
                match self.screens().last() {
                    Some(&top) if top != self.displayed() => self.show(top, Style::None),
                    _ => Outcome::default(),
                }
            }
        }
    }

    pub fn showing(showing: Showing) -> Shown {
        let animate = showing.attached && showing.requested != Style::None;
        Shown {
            style: if animate { showing.requested } else { Style::None },
            aborts_swipe: showing.attached && (!animate || (showing.requested == Style::Push && showing.swiping)),
            removes_previous: showing.leaves || showing.keep_left > 0.,
        }
    }

    pub fn begin(&mut self, screen: u64) -> u64 {
        let turn = self.screens.begin(screen);
        if self.turns.len() == REMEMBERED_TURNS {
            self.turns.pop_front();
            self.first_turn += 1;
        }
        self.turns.push_back(turn);
        self.first_turn + self.turns.len() as u64 - 1
    }

    fn turn(&self, turn: u64) -> Option<Turn<u64>> {
        self.turns.get(usize::try_from(turn.checked_sub(self.first_turn)?).ok()?).copied()
    }

    pub fn commit(&mut self, turn: u64) {
        if let Some(turn) = self.turn(turn) {
            self.screens.show(turn);
        }
    }

    pub fn is_current(&self, turn: u64) -> bool {
        self.turn(turn).is_some_and(|turn| self.screens.is_current(turn))
    }

    pub fn has_left(&self, turn: u64) -> bool {
        self.turn(turn).is_some_and(|turn| self.screens.has_left(turn))
    }

    pub fn unlock(&mut self, turn: u64) {
        if let Some(turn) = self.turn(turn) {
            self.screens.unlock(turn);
        }
    }

    pub fn depart(&self, turn: u64, animated: bool, keep_left: f64, previous_keep_left: f64) -> Departure {
        let Some(turn) = self.turn(turn) else { return Departure::Stay };
        if !self.screens.has_left(turn) {
            Departure::Stay
        } else if !self.screens().contains(&turn.previous) {
            Departure::Release
        } else if !animated || keep_left == 0. || previous_keep_left > 0. {
            Departure::Detach
        } else {
            Departure::Stay
        }
    }
}

#[derive(Clone, Copy, Debug)]
pub struct Change {
    pub push: bool,
    pub interactive: bool,
    pub attached: bool,
    pub base: f64,
    pub section: Option<f64>,
    pub shift: Option<f64>,
    pub from: f64,
    pub finger: Option<f64>,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Plan {
    pub incoming_from: f64,
    pub incoming_to: f64,
    pub outgoing_from: f64,
    pub outgoing_to: f64,
    pub duration: f64,
    pub incoming_backdrop: Option<f32>,
    pub outgoing_backdrop: Option<f32>,
    pub fades_incoming: bool,
    pub alpha: f32,
    pub fade_duration: f64,
    pub parks_first: bool,
}

impl Plan {
    pub fn new(stage: StageGeometry, change: Change, incoming: PageMetrics, outgoing: PageMetrics) -> Self {
        let duration = change.section.unwrap_or_else(|| stage.scaled(change.base));
        let staging = Staging::new(change.push, change.interactive, duration);
        let route = stage.transition(change.push, incoming, outgoing, change.from, change.finger, change.shift);
        let (page, alpha, fade_duration) = staging.fade;
        Self {
            incoming_from: route.incoming_from,
            incoming_to: route.incoming_to,
            outgoing_from: route.outgoing_from,
            outgoing_to: route.outgoing_to,
            duration,
            incoming_backdrop: staging.incoming_backdrop,
            outgoing_backdrop: staging.outgoing_backdrop,
            fades_incoming: page == Page::Incoming,
            alpha,
            fade_duration,
            parks_first: staging.parks_before_attach(change.attached),
        }
    }
}
