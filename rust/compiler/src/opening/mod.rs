//! Which document a screen gets: the bundled page, a changed one or a kept copy.
//!
//! * `resolver`, `module_overrides`: skins, the user's components and the other rules of `ScreenResolver`.
//! * `module_catalog`, `compile_cache`: the components and what was compiled from them.
//! * `checks`: the libraries and contract checks of a compiled screen.

pub mod checks;
pub mod choice;
pub mod compile_cache;
pub mod loom_compiler_host;
pub mod module_catalog;
pub mod module_overrides;
pub mod paths;
pub mod resolver;

pub use crate::changes::*;
