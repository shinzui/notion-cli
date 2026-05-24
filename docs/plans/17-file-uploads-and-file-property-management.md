---
id: 17
slug: file-uploads-and-file-property-management
title: "File Uploads and File Property Management"
kind: exec-plan
created_at: 2026-03-31T16:05:15Z
intention: "intention_01kn24s6dzehhacmscrersm04h"
---


# File Uploads and File Property Management

This ExecPlan is a living document. The sections Progress, Surprises & Discoveries,
Decision Log, and Outcomes & Retrospective must be kept up to date as work proceeds.

This document is maintained in accordance with `.claude/skills/exec-plan/PLANS.md`.


## Purpose / Big Picture

After this change, users can manage file properties on Notion pages and add media blocks
from the CLI. Concretely, users will be able to:

1. **See file details** — `page props` shows file names and URLs instead of just a count.
2. **Attach external URLs** to file properties — `page set --prop "Attachments=https://example.com/report.pdf"`.
3. **Add media blocks** — `block add image --url https://example.com/photo.jpg PARENT_ID`.
4. **Upload local files** — `page set --file Attachments=./report.pdf` uploads a file to Notion and attaches it to the property (requires notion-client library extension).
5. **Upload files as blocks** — `block add image --file ./photo.jpg PARENT_ID` uploads and embeds as an image block.


## Progress

- [x] Milestone 1: Enhanced file property display in `page props` (2026-03-31)
  - [x] Update `formatPropertyValue` for `FilesValue` to show file names and URLs (2026-03-31)
  - [x] Handle `FileUploadFileValue` variant (completed in Milestone 4) (2026-03-31)
  - [x] Update `printPropEntry` to render multi-line file lists (2026-03-31)
  - [ ] Verify with `page props` on a page that has file properties
- [x] Milestone 2: Set file properties via external URLs (2026-03-31)
  - [x] Update `parsePropertyValue` for `FilesSchema` to accept comma-separated URLs (2026-03-31)
  - [ ] Verify round-trip: set files, then view with `page props`
- [x] Milestone 3: Media block creation via external URLs (2026-03-31)
  - [x] Add `image`, `video`, `audio`, `file`, `pdf` block types to `buildBlockContent` (2026-03-31)
  - [x] Add `--url` flag to `block add` for specifying external file URL (2026-03-31)
  - [x] Add `--caption` flag to `block add` for media block captions (2026-03-31)
  - [x] Add `--file-name` flag for file blocks (2026-03-31)
  - [x] Add media block rendering to Block/Print.hs (2026-03-31)
  - [ ] Verify by adding an image block and viewing it
- [x] Milestone 4: Bump notion-client to 0.6.1.0 (2026-03-31)
  - [x] Update `notion-cli.cabal` dependency bound to `>=0.6.1.0` (2026-03-31)
  - [x] Update flake inputs to commit 1746b9b (2026-03-31)
  - [x] Verify build succeeds with the new dependency (2026-03-31)
- [x] Milestone 5: Local file upload integration in CLI (2026-03-31)
  - [x] Add `--file` flag to `page set` for uploading local files to file properties (2026-03-31)
  - [x] Add `--file` flag to `block add` for uploading local files as media blocks (2026-03-31)
  - [x] Implement upload helper using `mkSinglePartUpload` → `mkSendFileUpload` → `completeFileUpload` flow (2026-03-31)
  - [x] Add MIME type inference from file extension (2026-03-31)
  - [ ] Verify end-to-end: upload local file, check it appears in Notion


## Surprises & Discoveries

- The nix flake pins notion-client to a specific GitHub revision (43d655f) that is pre-0.6.1.0. The `FileUploadFileValue` constructor and `filesValue`/`fileUploadFilesValue` smart constructors are not available until the flake input is updated. Milestones 1-3 must use only types present in the pinned version. `FileValue(..)` import works for `InternalFileValue` and `ExternalFileValue` only.


## Decision Log

- Decision: Phase the work into five milestones. Milestones 1-3 use existing notion-client types; Milestone 4 bumps to 0.6.1.0; Milestone 5 uses the new upload API.
  Rationale: Milestones 1-3 deliver immediate value with the existing `filesValue` and `imageBlock` constructors. notion-client 0.6.1.0 ships complete file upload support (`Notion.V1.FileUploads` module), so Milestone 4 is just a dependency bump rather than library development.
  Date: 2026-03-31

- Decision: Use comma-separated URLs for multi-file property values (same pattern as multi-select).
  Rationale: Consistent with existing `parsePropertyValue` conventions for multi-value properties like `MultiSelectSchema` and `RelationSchema`.
  Date: 2026-03-31

- Decision: Add `--url` and `--caption` flags to `block add` rather than overloading the text content argument.
  Rationale: Media blocks use a URL (not rich text content) as their primary data. Overloading `--content` would be confusing since the semantics differ from text blocks. Separate flags make the intent clear.
  Date: 2026-03-31

- Decision: File upload uses notion-client 0.6.1.0's three-step flow: `createFileUpload` → `sendFileUploadContent` → `completeFileUpload`.
  Rationale: notion-client 0.6.1.0 provides `mkSinglePartUpload`, `mkSendFileUpload`, and the `completeFileUpload` method. The single-part flow is the simplest for CLI usage where files are typically small-to-medium.
  Date: 2026-03-31

- Decision: Changed `pageSetParser` from `some` to `many` for `--prop` to allow `--file`-only invocations.
  Rationale: Users may want to upload files without setting text properties. Added explicit validation that at least one `--prop` or `--file` is required.
  Date: 2026-03-31


## Outcomes & Retrospective

All five milestones implemented and building successfully on 2026-03-31.

**What was delivered:**
- Milestone 1: `page props` now shows individual file entries with name, type tag ([internal]/[external]/[upload]), and URL.
- Milestone 2: `page set --prop "Files=URL1,URL2"` sets file properties using external URLs with validation.
- Milestone 3: `block add image/video/audio/file/pdf --url URL` creates media blocks with `--caption` and `--file-name` support.
- Milestone 4: notion-client bumped to 0.6.1.0, gaining file upload API and FileUploadFileValue variant.
- Milestone 5: `page set --file "Prop=./file.pdf"` and `block add image --file ./photo.jpg` upload local files via the three-step API.

**Surprises:**
- The nix flake pinned notion-client to a pre-0.6.1.0 commit, so FileUploadFileValue was unavailable until Milestone 4. Milestones 1-3 were implemented against the pinned version without issue.
- The `id` field on `FileUploadObject` conflicted with `Prelude.id`; resolved using record pattern matching.
- The `pageSetParser` changed `--prop` from `some` to `many` to allow `--file`-only invocations, with an explicit validation that at least one `--prop` or `--file` is provided.

**Pending verification:** End-to-end testing against live Notion API for all milestones.


## Context and Orientation

### Project structure

The CLI lives in `/Users/shinzui/Keikaku/bokuno/notion-cli`. The source tree follows a consistent module pattern per command:

```
src/NotionCli/Commands/<Command>/
├── Types.hs      -- ADTs for command options
├── Parser.hs     -- optparse-applicative parsers
├── Handler.hs    -- Business logic, API calls
├── Print.hs      -- Output formatting
└── <Extra>.hs    -- E.g., PropertyParse.hs, Filter.hs
```

Commands are registered in `src/NotionCli/Cli.hs` via a `Command` sum type and dispatched through `handleCommand`.

### Key files for this plan

| File | Role |
|------|------|
| `src/NotionCli/Commands/Page/Print.hs` | `formatPropertyValue` renders property values for display. Currently shows `FilesValue` as just a count (`"3 files"`). |
| `src/NotionCli/Commands/Page/PropertyParse.hs` | `parsePropertyValue` converts CLI text input into `PropertyValue`. Currently rejects `FilesSchema` with an error. |
| `src/NotionCli/Commands/Page/Handler.hs` | `handlePageCommand` dispatches page subcommands. `PageSet` validates and applies property assignments. |
| `src/NotionCli/Commands/Page/Types.hs` | `PageSetOpts` holds `propAssignments :: ![(Text, Text)]`. |
| `src/NotionCli/Commands/Page/Parser.hs` | `pageSetParser` parses `--prop NAME=VALUE` flags. |
| `src/NotionCli/Commands/Block/Handler.hs` | `buildBlockContent` maps type names to `BlockContent` constructors. Currently supports text blocks, code, divider, bookmark, equation — no media blocks. |
| `src/NotionCli/Commands/Block/Types.hs` | `BlockAddOpts` holds the CLI flags for `block add`. |
| `src/NotionCli/Commands/Block/Parser.hs` | Parser for `block add` options. |

### notion-client library types (v0.6.1.0)

The notion-client library is at `/Users/shinzui/Keikaku/bokuno/libraries/haskell/notion-client`.

**File property types** (in `Notion.V1.PropertyValue`):

```haskell
data FileValue
  = InternalFileValue { name :: Text, file :: File }
  | ExternalFileValue { name :: Text, external :: ExternalFile }
  | FileUploadFileValue { name :: Text, fileUploadId :: UUID }  -- NEW in 0.6.1.0

-- Smart constructor for external file properties:
filesValue :: [Text] -> PropertyValue
filesValue urls = FilesValue "" (Vector.fromList (map (\u -> ExternalFileValue "" (ExternalFile u)) urls))

-- Smart constructor for uploaded file properties (NEW in 0.6.1.0):
fileUploadFilesValue :: [(Text, UUID)] -> PropertyValue
```

**File upload types** (in `Notion.V1.FileUploads` — NEW in 0.6.1.0):

```haskell
type FileUploadID = UUID

data FileUploadStatus = Pending | Uploaded | Expired | Failed

data FileUploadObject = FileUploadObject
  { id :: FileUploadID
  , object :: Text
  , status :: FileUploadStatus
  , filename :: Maybe Text
  , contentType :: Maybe Text
  , contentLength :: Maybe Natural
  , createdTime :: POSIXTime
  , lastEditedTime :: POSIXTime
  , createdBy :: Value
  , inTrash :: Bool
  , expiryTime :: Maybe POSIXTime
  , numberOfParts :: Maybe NumberOfParts
  , fileImportResult :: Maybe FileImportResult
  }

data CreateFileUpload = CreateFileUpload
  { mode :: Maybe Text, filename :: Maybe Text, contentType :: Maybe Text
  , numberOfParts :: Maybe Natural, externalUrl :: Maybe Text }

data SendFileUpload = SendFileUpload
  { filePath :: FilePath, fileName :: Text, fileContentType :: Text
  , partNumber :: Maybe Natural }

-- Smart constructors:
mkSinglePartUpload :: Maybe Text -> CreateFileUpload
mkMultiPartUpload :: Text -> Natural -> Maybe Text -> CreateFileUpload
mkExternalUrlUpload :: Text -> Maybe Text -> CreateFileUpload
mkSendFileUpload :: FilePath -> Text -> Text -> SendFileUpload
```

**Methods record** (in `Notion.V1`) — new file upload methods in 0.6.1.0:

```haskell
createFileUpload :: CreateFileUpload -> IO FileUploadObject
retrieveFileUpload :: FileUploadID -> IO FileUploadObject
sendFileUploadContent :: FileUploadID -> SendFileUpload -> IO FileUploadObject
completeFileUpload :: FileUploadID -> IO FileUploadObject
listFileUploads :: Maybe FileUploadStatus -> Maybe Text -> Maybe Natural -> IO (ListOf FileUploadObject)
```

**Block file types** (in `Notion.V1.BlockContent`):

```haskell
data FileSource
  = ExternalSource ExternalFile
  | NotionSource File
  | FileUploadSource UUID

-- Smart constructor:
imageBlock :: FileSource -> BlockContent
imageBlock src = ImageBlock src Vector.empty

-- Media block constructors in BlockContent:
-- ImageBlock { imageSource :: FileSource, caption :: Vector RichText }
-- VideoBlock { videoSource :: FileSource, caption :: Vector RichText }
-- AudioBlock { audioSource :: FileSource }
-- FileBlock  { fileSource :: FileSource, caption :: Vector RichText, fileName :: Maybe Text }
-- PdfBlock   { pdfSource :: FileSource, caption :: Vector RichText }
```

**Common types** (in `Notion.V1.Common`):

```haskell
data File = File { url :: Text, expiryTime :: Maybe POSIXTime }
newtype ExternalFile = ExternalFile { url :: Text }
```

### Terms

- **File property**: A Notion page property of type "files" that holds a list of file references (internal, external URLs, or uploaded files).
- **FileValue**: The Haskell type representing a single file entry — `InternalFileValue` (Notion-hosted), `ExternalFileValue` (external URL), or `FileUploadFileValue` (uploaded via file upload API).
- **FileSource**: The discriminated union for file references in blocks — external URL, Notion-hosted, or uploaded file.
- **Media block**: A block that embeds a file — image, video, audio, file, or PDF.
- **File upload flow**: The three-step Notion API flow: (1) `createFileUpload` with `mkSinglePartUpload` to get an upload ID, (2) `sendFileUploadContent` with `mkSendFileUpload` to send the binary, (3) `completeFileUpload` to finalize. The upload ID is then referenced via `FileUploadSource` in blocks or `fileUploadFilesValue` in properties.


## Plan of Work

### Milestone 1: Enhanced File Property Display

**Scope**: Improve `page props` output to show individual file names and URLs instead of just a count.

**What exists after**: Running `notion-cli page props SOME_PAGE` on a page with a files property shows each file's name and URL.

**Acceptance criteria**:
- `FilesValue` entries display file name and URL on separate indented lines.
- Internal files show `[internal]` tag and URL.
- External files show `[external]` tag and URL.
- Uploaded files show `[upload]` tag and upload ID (new `FileUploadFileValue` variant in 0.6.1.0).
- Empty file properties show `(empty)`.
- JSON output is unaffected (already includes full data via `ToJSON`).

#### Changes

**`src/NotionCli/Commands/Page/Print.hs`**:

In `formatPropertyValue`, replace the `FilesValue` case. Currently:

```haskell
FilesValue _ files -> Text.pack (show (Vector.length files)) <> " files"
```

Change to show count as summary on the first line. Then in `printPropEntry`, detect `FilesValue` and print each file on indented lines below.

Add a helper function `printFileValues` that iterates over the `Vector FileValue` and prints each entry:
- `InternalFileValue{name, file = File{url}}` → `"    name  [internal]  url"`
- `ExternalFileValue{name, external = ExternalFile{url}}` → `"    name  [external]  url"`
- `FileUploadFileValue{name, fileUploadId = UUID uid}` → `"    name  [upload]  uid"`

Import `FileValue(..)` from `Notion.V1.PropertyValue`.

---

### Milestone 2: Set File Properties via External URLs

**Scope**: Enable `page set --prop "Attachments=https://example.com/a.pdf,https://example.com/b.pdf"` to set file properties with external URLs.

**What exists after**: Users can set file properties on pages from the CLI using comma-separated external URLs.

**Acceptance criteria**:
- `page set --prop "Files=https://example.com/doc.pdf"` sets a single external file.
- `page set --prop "Files=https://a.com/1.pdf,https://b.com/2.pdf"` sets multiple files.
- `page set --prop "Files="` clears the file property (empty string → empty list).
- Validation: values must look like URLs (start with `http://` or `https://`).
- Round-trip: set files, then `page props` shows the URLs.

#### Changes

**`src/NotionCli/Commands/Page/PropertyParse.hs`**:

Replace the `FilesSchema` case in `parsePropertyValue`. Currently returns `Left "Property type 'files' cannot be set from the CLI"`. Change to:

```haskell
FilesSchema{} ->
    if Text.null rawValue
        then Right $ filesValue []
        else
            let urls = map Text.strip (Text.splitOn "," rawValue)
                invalid = filter (\u -> not (Text.isPrefixOf "http://" u || Text.isPrefixOf "https://" u)) urls
             in if null invalid
                    then Right $ filesValue urls
                    else Left $ "Invalid URL(s): " <> Text.intercalate ", " invalid <> ". File URLs must start with http:// or https://"
```

Add `filesValue` to the import from `Notion.V1.PropertyValue`.

---

### Milestone 3: Media Block Creation via External URLs

**Scope**: Add support for creating media blocks (image, video, audio, file, pdf) via `block add` using external URLs.

**What exists after**: `block add image --url https://example.com/photo.jpg PARENT_ID` creates an image block.

**Acceptance criteria**:
- `block add image --url URL PARENT_ID` creates an image block.
- `block add video --url URL PARENT_ID` creates a video block.
- `block add audio --url URL PARENT_ID` creates an audio block.
- `block add file --url URL PARENT_ID` creates a file block.
- `block add pdf --url URL PARENT_ID` creates a PDF block.
- `--caption TEXT` adds a caption to image, video, file, and pdf blocks.
- `--file-name TEXT` sets the display name for file blocks.
- Error if `--url` is missing for media block types.

#### Changes

**`src/NotionCli/Commands/Block/Types.hs`**:

Add new fields to `BlockAddOpts`:

```haskell
data BlockAddOpts = BlockAddOpts
    { parentId :: !Text
    , blockType :: !Text
    , contentText :: !(Maybe Text)
    , useStdin :: !Bool
    , afterBlockId :: !(Maybe Text)
    , insertAtStart :: !Bool
    , checked :: !Bool
    , language :: !(Maybe Text)
    , urlSource :: !(Maybe Text)       -- NEW: --url flag for media blocks
    , captionText :: !(Maybe Text)     -- NEW: --caption flag for media blocks
    , fileName :: !(Maybe Text)        -- NEW: --file-name flag for file blocks
    , jsonOutput :: !Bool
    }
```

**`src/NotionCli/Commands/Block/Parser.hs`**:

Add parsers for `--url`, `--caption`, and `--file-name` flags in the `blockAddParser`.

**`src/NotionCli/Commands/Block/Handler.hs`**:

Update `buildBlockContent` signature to accept the new optional URL, caption, and file name. Add cases for media block types:

```haskell
"image" -> requireUrl mUrl >>= \u -> Right $ ImageBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption)
"video" -> requireUrl mUrl >>= \u -> Right $ VideoBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption)
"audio" -> requireUrl mUrl >>= \u -> Right $ AudioBlock (ExternalSource (ExternalFile u))
"file"  -> requireUrl mUrl >>= \u -> Right $ FileBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption) mFileName
"pdf"   -> requireUrl mUrl >>= \u -> Right $ PdfBlock (ExternalSource (ExternalFile u)) (mkCaption mCaption)
```

Add helper functions:
- `requireUrl :: Maybe Text -> Either Text Text` — fails if URL not provided.
- `mkCaption :: Maybe Text -> Vector RichText` — converts optional caption text to rich text vector.

Import `ExternalFile(..)` from `Notion.V1.Common` and media block constructors from `Notion.V1.BlockContent`.

Update the error message listing supported block types to include the new media types.

Also update the `handleBlockCommand` call site in `BlockAdd` to pass the new fields to `buildBlockContent`.

**`src/NotionCli/Commands/Block/Print.hs`**:

Ensure `renderBlock` handles all media block types (it already handles `ImageBlock`; add `VideoBlock`, `AudioBlock`, `FileBlock`, `PdfBlock`).

---

### Milestone 4: Bump notion-client to 0.6.1.0

**Scope**: Update the notion-cli dependency on notion-client from `>=0.6.0.0` to `>=0.6.1.0` to gain access to the file upload API.

**What exists after**: The CLI builds against notion-client 0.6.1.0, which provides `Notion.V1.FileUploads` with `createFileUpload`, `sendFileUploadContent`, `completeFileUpload`, and all supporting types.

**Acceptance criteria**:
- `notion-cli.cabal` declares `notion-client >=0.6.1.0 && <0.7`.
- `nix build` succeeds.
- The `Methods` record includes `createFileUpload`, `sendFileUploadContent`, `completeFileUpload`, `retrieveFileUpload`, and `listFileUploads`.

#### Changes

**`notion-cli.cabal`**:

Update both dependency lines (library and executable sections):

```
notion-client >=0.6.0.0 && <0.7
```
→
```
notion-client >=0.6.1.0 && <0.7
```

**`flake.nix`** (if needed): Update flake inputs to pick up the new library version. Run `nix flake update` or update the specific input.

---

### Milestone 5: Local File Upload Integration in CLI

**Scope**: Add `--file` flag to `page set` and `block add` to upload local files using the notion-client 0.6.1.0 file upload API.

**What exists after**: Users can upload local files from their filesystem and attach them to Notion pages or blocks.

**Acceptance criteria**:
- `page set --file "Attachments=./report.pdf" PAGE_ID` uploads the file and attaches it.
- `block add image --file ./photo.jpg PARENT_ID` uploads and creates an image block.
- MIME type is inferred from file extension.
- Error if the file does not exist.

#### Upload flow (using notion-client 0.6.1.0 API)

For each local file, the CLI performs three API calls:

```haskell
import Notion.V1.FileUploads (mkSinglePartUpload, mkSendFileUpload, FileUploadObject(..))

-- Step 1: Create upload object
upload <- createFileUpload methods (mkSinglePartUpload (Just "report.pdf"))

-- Step 2: Send file content (multipart)
_ <- sendFileUploadContent methods (id upload) (mkSendFileUpload "/path/to/report.pdf" "report.pdf" "application/pdf")

-- Step 3: Finalize
completed <- completeFileUpload methods (id upload)

-- Step 4a: Reference in file property
let propVal = fileUploadFilesValue [("report.pdf", id completed)]

-- Step 4b: OR reference in block
let blockContent = ImageBlock (FileUploadSource (id completed)) Vector.empty
```

#### Changes

**New file `src/NotionCli/MimeType.hs`**:

```haskell
module NotionCli.MimeType (inferMimeType) where

inferMimeType :: FilePath -> Text
```

Map common extensions to MIME types (`.pdf` → `application/pdf`, `.jpg`/`.jpeg` → `image/jpeg`, `.png` → `image/png`, `.gif` → `image/gif`, `.webp` → `image/webp`, `.mp4` → `video/mp4`, `.mp3` → `audio/mpeg`, `.wav` → `audio/wav`, `.csv` → `text/csv`, `.txt` → `text/plain`, `.html` → `text/html`, `.json` → `application/json`, `.zip` → `application/zip`). Default to `application/octet-stream`.

**New file `src/NotionCli/FileUpload.hs`**:

Shared upload helper used by both Page and Block handlers:

```haskell
module NotionCli.FileUpload (uploadFile) where

import Notion.V1 (Methods(..))
import Notion.V1.FileUploads (FileUploadObject(..), mkSinglePartUpload, mkSendFileUpload)
import Notion.V1.Common (UUID)

-- | Upload a local file to Notion and return its upload ID.
-- Performs the three-step flow: create → send → complete.
uploadFile :: Methods -> FilePath -> Text -> Text -> IO UUID
```

This function takes the Methods record, local file path, file name, and MIME content type. Returns the upload ID on success.

**`src/NotionCli/Commands/Page/Types.hs`**:

Add `fileAssignments :: ![(Text, FilePath)]` to `PageSetOpts`.

**`src/NotionCli/Commands/Page/Parser.hs`**:

Add `--file PROPERTY=PATH` option parser (repeatable, same pattern as `--prop`).

**`src/NotionCli/Commands/Page/Handler.hs`**:

In the `PageSet` handler, after processing `--prop` assignments, process `--file` assignments:
1. For each `(propName, filePath)`:
   - Verify the file exists
   - Extract filename from path
   - Infer MIME type via `inferMimeType`
   - Call `uploadFile` to upload and get the UUID
   - Build property value via `fileUploadFilesValue [(filename, uploadId)]`
2. Merge file property values with text property assignments.
3. Apply the combined update via `updatePage`.

Import `Notion.V1.PropertyValue (fileUploadFilesValue)` and `NotionCli.FileUpload (uploadFile)` and `NotionCli.MimeType (inferMimeType)`.

**`src/NotionCli/Commands/Block/Types.hs`**:

Add `filePath :: !(Maybe FilePath)` to `BlockAddOpts`.

**`src/NotionCli/Commands/Block/Parser.hs`**:

Add `--file PATH` option parser.

**`src/NotionCli/Commands/Block/Handler.hs`**:

In `BlockAdd`, when `--file` is provided (and `--url` is not):
1. Verify the file exists.
2. Extract filename, infer MIME type.
3. Call `uploadFile` to get the upload UUID.
4. Use `FileUploadSource uploadId` as the `FileSource` for the media block.

Import `Notion.V1.BlockContent (FileSource(..))`, `NotionCli.FileUpload (uploadFile)`, and `NotionCli.MimeType (inferMimeType)`.

**`notion-cli.cabal`**:

Add `NotionCli.MimeType` and `NotionCli.FileUpload` to the `exposed-modules` list.


## Concrete Steps

All commands are run from the project root: `/Users/shinzui/Keikaku/bokuno/notion-cli`.

### Build after each milestone

```sh
nix build
```

Expected: build succeeds with no errors.

### Format before committing

```sh
nix fmt
```

### Test file property display (Milestone 1)

```sh
# Find a page with file properties
result/bin/notion-cli page props PAGE_WITH_FILES

# Expected output (human format):
# Properties
#   Attachments  files  2 files
#     report.pdf  [external]  https://example.com/report.pdf
#     photo.jpg   [internal]  https://prod-files-secure.s3.us-west-2...
```

### Test file property setting (Milestone 2)

```sh
# Set a file property
result/bin/notion-cli page set --prop "Attachments=https://example.com/new-file.pdf" PAGE_ID

# Expected: Updated page: https://www.notion.so/...
#           Set Attachments

# Verify
result/bin/notion-cli page props PAGE_ID
# Expected: Attachments shows the new URL

# Clear files
result/bin/notion-cli page set --prop "Attachments=" PAGE_ID
# Expected: Attachments shows (empty)
```

### Test media block creation (Milestone 3)

```sh
# Add an image block
result/bin/notion-cli block add image --url "https://images.unsplash.com/photo-example" PAGE_ID

# Expected: Created 1 block(s):
#           [image] ...

# Add with caption
result/bin/notion-cli block add image --url "https://example.com/photo.jpg" --caption "A scenic view" PAGE_ID
```

### Bump notion-client (Milestone 4)

```sh
# After updating cabal bounds
nix build

# Expected: build succeeds
```

### Test file upload (Milestone 5)

```sh
# Upload a file to a page property
result/bin/notion-cli page set --file "Attachments=./test-file.pdf" PAGE_ID

# Expected: Uploading test-file.pdf...
#           Updated page: https://www.notion.so/...
#           Set Attachments

# Upload as an image block
result/bin/notion-cli block add image --file ./test-image.png PAGE_ID

# Expected: Uploading test-image.png...
#           Created 1 block(s):
#           [image] ...
```


## Validation and Acceptance

### Milestone 1
- Run `page props` on a page with file properties: each file is listed with name, type tag, and URL.
- Run `page props --json` on the same page: output is unchanged (JSON already includes full data).
- Run `page props` on a page with no file properties: no errors, files section shows `(empty)` if the property exists.

### Milestone 2
- Set a single external URL: `page set --prop "Files=https://example.com/a.pdf" PAGE_ID` succeeds.
- Set multiple URLs: `page set --prop "Files=https://a.com/1.pdf,https://b.com/2.pdf" PAGE_ID` succeeds.
- Clear files: `page set --prop "Files=" PAGE_ID` clears the property.
- Invalid URL rejected: `page set --prop "Files=not-a-url" PAGE_ID` prints error about invalid URL.
- Round-trip: set files, then `page props` shows the URLs correctly.

### Milestone 3
- `block add image --url https://example.com/photo.jpg PAGE_ID` creates an image block visible in Notion.
- `block add pdf --url https://example.com/doc.pdf --caption "Documentation" PAGE_ID` creates a PDF block with caption.
- `block add image PAGE_ID` without `--url` prints error about missing URL.
- `block add file --url https://example.com/data.csv --file-name "data.csv" PAGE_ID` creates a file block with display name.

### Milestone 4
- `notion-cli.cabal` declares `notion-client >=0.6.1.0 && <0.7`.
- `nix build` succeeds with the updated dependency.

### Milestone 5
- `page set --file "Attachments=./test.pdf" PAGE_ID` uploads the file and attaches it.
- `block add image --file ./test.png PAGE_ID` uploads and creates an image block.
- Non-existent file path produces a clear error message.
- Uploaded files are visible in the Notion web UI.


## Idempotence and Recovery

- **Milestone 1** (display-only): No state changes. Safe to re-run at any point.
- **Milestone 2**: Setting file properties is idempotent — re-running with the same URLs produces the same result. Clearing files is also idempotent.
- **Milestone 3**: Adding blocks is not idempotent — each invocation creates a new block. To recover from duplicate blocks, use `block delete`.
- **Milestone 4** (dependency bump): Safe to repeat. `nix build` is deterministic.
- **Milestone 5**: File uploads create new upload objects each time. If an upload partially fails (e.g., `sendFileUploadContent` succeeds but `completeFileUpload` fails), the upload object remains in a pending state on the Notion side. Re-running will create a fresh upload.
- **Build failures**: `nix build` is deterministic and safe to retry.
- **Partial commits**: Each milestone is independently committable. If a later milestone fails, earlier milestones remain functional.


## Interfaces and Dependencies

### Milestone 1 — no new dependencies

In `src/NotionCli/Commands/Page/Print.hs`, add:

```haskell
import Notion.V1.PropertyValue (FileValue(..))
```

Modified functions:
```haskell
formatPropertyValue :: PropertyValue -> Text  -- update FilesValue case
printPropEntry :: Maybe (Map.Map Text PropertySchema) -> (Text, PropertyValue) -> IO ()  -- add file detail lines
```

### Milestone 2 — no new dependencies

In `src/NotionCli/Commands/Page/PropertyParse.hs`, add:

```haskell
import Notion.V1.PropertyValue (filesValue)
```

Modified functions:
```haskell
parsePropertyValue :: PropertySchema -> Text -> Either Text PropertyValue  -- update FilesSchema case
```

### Milestone 3 — no new dependencies (imports from existing notion-client)

In `src/NotionCli/Commands/Block/Handler.hs`, add:

```haskell
import Notion.V1.Common (ExternalFile(..))
import Notion.V1.BlockContent (FileSource(..), BlockContent(..), imageBlock)
```

Modified types:
```haskell
-- In src/NotionCli/Commands/Block/Types.hs:
data BlockAddOpts = BlockAddOpts
    { ...existing fields...
    , urlSource :: !(Maybe Text)
    , captionText :: !(Maybe Text)
    , fileName :: !(Maybe Text)
    , jsonOutput :: !Bool
    }
```

Modified functions:
```haskell
buildBlockContent :: Text -> Maybe Text -> Maybe Text -> Bool -> Maybe Text -> Maybe Text -> Maybe Text -> Either Text BlockContent
```

### Milestone 4 — dependency bump only

```
-- notion-cli.cabal (both library and executable sections):
notion-client >=0.6.1.0 && <0.7
```

No code changes. The new types and methods become available for Milestone 5.

### Milestone 5 — two new modules in notion-cli

New modules:
```haskell
-- src/NotionCli/MimeType.hs
module NotionCli.MimeType (inferMimeType) where
inferMimeType :: FilePath -> Text

-- src/NotionCli/FileUpload.hs
module NotionCli.FileUpload (uploadFile) where
import Notion.V1 (Methods(..))
import Notion.V1.FileUploads (FileUploadObject(..), mkSinglePartUpload, mkSendFileUpload)
import Notion.V1.Common (UUID)

uploadFile :: Methods -> FilePath -> Text -> Text -> IO UUID
```

New imports in handlers:
```haskell
-- In src/NotionCli/Commands/Page/Handler.hs:
import Notion.V1.PropertyValue (fileUploadFilesValue)
import NotionCli.FileUpload (uploadFile)
import NotionCli.MimeType (inferMimeType)

-- In src/NotionCli/Commands/Block/Handler.hs:
import Notion.V1.BlockContent (FileSource(..))
import NotionCli.FileUpload (uploadFile)
import NotionCli.MimeType (inferMimeType)
```

Modified types:
```haskell
-- In src/NotionCli/Commands/Page/Types.hs:
data PageSetOpts = PageSetOpts
    { pageId :: !(Maybe Text)
    , propAssignments :: ![(Text, Text)]
    , fileAssignments :: ![(Text, FilePath)]   -- NEW
    }

-- In src/NotionCli/Commands/Block/Types.hs:
data BlockAddOpts = BlockAddOpts
    { ...all M3 fields...
    , filePath :: !(Maybe FilePath)            -- NEW
    }
```


---

## Revision History

- **2026-03-31 (rev 1)**: Updated plan to use notion-client 0.6.1.0 (released with full file upload support). Milestone 4 changed from "build file upload API in notion-client" to "bump dependency to 0.6.1.0". Updated all type definitions and API references to match actual 0.6.1.0 API (`FileUploadObject`, `CreateFileUpload`, `SendFileUpload`, `mkSinglePartUpload`, `mkSendFileUpload`, `completeFileUpload`, `fileUploadFilesValue`, `FileUploadFileValue` variant). Updated Milestone 5 upload flow to use the three-step `create → send → complete` pattern. Added `FileUpload.hs` shared helper module.
