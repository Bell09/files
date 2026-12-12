use std::{borrow::Cow, mem};

use files_config::{FILES, keymap::ChordArc, which::SortBy};
use files_shared::{natsort, translit::Transliterator};

#[derive(Clone, Copy, PartialEq)]
pub struct WhichSorter {
	by:        SortBy,
	sensitive: bool,
	reverse:   bool,
	translit:  bool,
}

impl Default for WhichSorter {
	fn default() -> Self {
		Self {
			by:        FILES.which.sort_by,
			sensitive: FILES.which.sort_sensitive,
			reverse:   FILES.which.sort_reverse,
			translit:  FILES.which.sort_translit,
		}
	}
}

impl WhichSorter {
	pub fn sort(&self, items: &mut Vec<ChordArc>) {
		if self.by == SortBy::None || items.is_empty() {
			return;
		}

		let mut indices = Vec::with_capacity(items.len());
		let mut entities = Vec::with_capacity(items.len());
		for (i, ctrl) in items.iter().enumerate() {
			indices.push(i);
			entities.push(match self.by {
				SortBy::None => unreachable!(),
				SortBy::Key => Cow::Owned(ctrl.on()),
				SortBy::Desc => ctrl.desc_or_run(),
			});
		}

		indices.sort_unstable_by(|&a, &b| {
			let ordering = if !self.translit {
				natsort(entities[a].as_bytes(), entities[b].as_bytes(), !self.sensitive)
			} else {
				natsort(
					entities[a].as_bytes().transliterate().as_bytes(),
					entities[b].as_bytes().transliterate().as_bytes(),
					!self.sensitive,
				)
			};

			if self.reverse { ordering.reverse() } else { ordering }
		});

		// TODO: remove the `mem::take` since that involves Arc atomics refcount changes
		*items = indices.into_iter().map(|i| mem::take(&mut items[i])).collect();
	}
}
