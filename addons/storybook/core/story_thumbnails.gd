extends RefCounted
## Reads and writes cached previews captured while browsing.

const THUMBNAIL_WIDTH: int = 384


static func load_texture(story_path: String) -> Texture2D:
	var cache_path: String = StoryCatalog.thumbnail_path(story_path)
	if not FileAccess.file_exists(cache_path):
		return null
	var image: Image = Image.new()
	if image.load(cache_path) != OK or image.is_empty():
		DirAccess.remove_absolute(cache_path)
		return null
	return ImageTexture.create_from_image(image)


## The viewport's picture scaled to THUMBNAIL_WIDTH. `pixelated` scales by whole numbers with nearest
## filtering where it can (pixel art stays sharp), then fits the width.
static func capture(viewport: SubViewport, pixelated: bool = false) -> Image:
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return null
	if pixelated:
		var whole: int = maxi(1, floori(float(THUMBNAIL_WIDTH) / image.get_width()))
		image.resize(image.get_width() * whole, image.get_height() * whole, Image.INTERPOLATE_NEAREST)
	var height: int = roundi(float(image.get_height()) * THUMBNAIL_WIDTH / image.get_width())
	if image.get_width() != THUMBNAIL_WIDTH:
		image.resize(THUMBNAIL_WIDTH, maxi(height, 1), Image.INTERPOLATE_NEAREST if pixelated else Image.INTERPOLATE_LANCZOS)
	return image


static func save_cached(story_path: String, image: Image) -> Error:
	var path: String = StoryCatalog.thumbnail_path(story_path)
	var result: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if result != OK:
		return result
	return image.save_webp(path, true, 0.84)
