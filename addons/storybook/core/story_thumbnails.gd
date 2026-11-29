class_name StoryThumbnails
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


static func capture(viewport: SubViewport) -> Image:
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return null
	var height: int = roundi(float(image.get_height()) * THUMBNAIL_WIDTH / image.get_width())
	image.resize(THUMBNAIL_WIDTH, maxi(height, 1), Image.INTERPOLATE_LANCZOS)
	return image


static func save_cached(story_path: String, image: Image) -> Error:
	var path: String = StoryCatalog.thumbnail_path(story_path)
	var result: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if result != OK:
		return result
	return image.save_webp(path, true, 0.84)
