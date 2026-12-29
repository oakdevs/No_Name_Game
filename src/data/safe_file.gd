extends RefCounted
## Crash-safe text file writes shared by the save, campaign, progress and settings managers.
## Preload this script; it has no class_name so it works without a project re-import.

const TMP_SUFFIX: String = ".tmp"
const BACKUP_SUFFIX: String = ".bak"


## Writes to a temp file and renames it over the target, so an interrupted write
## never leaves a half-written file under the real name.
static func write_text(path: String, text: String) -> Error:
	var tmp_path: String = path + TMP_SUFFIX
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var wrote: bool = file.store_string(text)
	file.close()
	if not wrote:
		remove(tmp_path)
		return ERR_FILE_CANT_WRITE
	var err: Error = DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path)
	)
	# Without the target, the temp file is the only good copy: recover() picks it up.
	if err != OK and FileAccess.file_exists(path):
		remove(tmp_path)
	return err


## Finishes a write that stopped between removing the old file and renaming the new one.
static func recover(path: String) -> void:
	var tmp_path: String = path + TMP_SUFFIX
	if FileAccess.file_exists(path) or not FileAccess.file_exists(tmp_path):
		return
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(tmp_path)) != OK or not (json.data is Dictionary):
		return
	DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path)
	)


## Copies a file the game could not read to "<path>.bak" before it is overwritten.
static func backup(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.copy_absolute(
		ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + BACKUP_SUFFIX)
	)


static func remove(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
