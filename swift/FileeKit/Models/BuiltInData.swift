import Foundation

/// Factory defaults: built-in presets and donut profiles created on first run or "Reset to defaults".
public enum BuiltInData {
    public static func createPresets() -> [Preset] {
        [
            // Images
            Preset(id: "to-png", name: "PNG", targetFormat: "png", icon: "photo"),
            Preset(id: "to-jpg", name: "JPG", targetFormat: "jpg", quality: 0.90, icon: "photo.fill"),
            Preset(id: "jpg-70", name: "JPG 70%", targetFormat: "jpg", quality: 0.70, outputPattern: "{name}_70", icon: "photo.fill"),
            Preset(id: "to-heic", name: "HEIC", targetFormat: "heic", quality: 0.80, icon: "photo.stack"),
            Preset(id: "to-avif", name: "AVIF", targetFormat: "avif", quality: 0.60, icon: "photo.stack"),
            Preset(id: "to-tiff", name: "TIFF", targetFormat: "tiff", icon: "doc.richtext"),
            Preset(id: "to-bmp", name: "BMP", targetFormat: "bmp", icon: "photo.artframe"),
            Preset(id: "to-gif", name: "GIF", targetFormat: "gif", icon: "rectangle.stack.badge.play"),
            Preset(id: "to-ico", name: "ICO", targetFormat: "ico", icon: "app.badge"),
            Preset(id: "to-pdf", name: "PDF", targetFormat: "pdf", icon: "doc.richtext.fill"),
            Preset(
                id: "half-size", name: "Half size", nameKey: "preset.half_size",
                targetFormat: Preset.sameAsSource, resizePercent: 50,
                outputPattern: "{name}_50", icon: "arrow.down.right.and.arrow.up.left",
                captionSameFormat: true
            ),
            Preset(
                id: "grayscale", name: "Grayscale", nameKey: "preset.grayscale",
                targetFormat: Preset.sameAsSource, grayscale: true,
                outputPattern: "{name}_gray", icon: "circle.lefthalf.filled",
                captionSameFormat: true
            ),
            Preset(
                id: "compress-image", name: "Compress image", nameKey: "preset.compress_image",
                targetFormat: Preset.sameAsSource, quality: 0.75, onlyIfSmaller: true,
                outputPattern: "{name}_compressed", icon: "arrow.down.circle",
                captionSameFormat: true
            ),

            // PDF
            Preset(
                id: "merge-pdf", name: "Merge PDF", nameKey: "preset.merge_pdf",
                targetFormat: "pdf", action: .mergePDF, outputPattern: "{name}_merged",
                icon: "doc.on.doc", caption: "PDF"
            ),

            // Text
            Preset(id: "to-txt", name: "TXT", targetFormat: "txt", icon: "doc.plaintext"),
            Preset(id: "to-md", name: "Markdown", targetFormat: "md", icon: "text.alignleft"),
            Preset(id: "to-html", name: "HTML", targetFormat: "html", icon: "chevron.left.forwardslash.chevron.right"),
            Preset(id: "to-rtf", name: "RTF", targetFormat: "rtf", icon: "doc.text"),

            // Audio
            Preset(id: "to-m4a", name: "M4A", targetFormat: "m4a", audioCodec: "aac", icon: "music.note"),
            Preset(id: "to-wav", name: "WAV", targetFormat: "wav", icon: "waveform"),
            Preset(id: "to-aiff", name: "AIFF", targetFormat: "aiff", icon: "waveform.circle"),
            Preset(id: "to-alac", name: "ALAC", targetFormat: "m4a", audioCodec: "alac", outputPattern: "{name}_alac", icon: "music.note.list"),

            // Video
            Preset(id: "to-mp4", name: "MP4", targetFormat: "mp4", videoPreset: "highest", icon: "film"),
            Preset(id: "mp4-720", name: "MP4 720p", targetFormat: "mp4", videoPreset: "720p", outputPattern: "{name}_720", icon: "film"),
            Preset(id: "to-mov", name: "MOV", targetFormat: "mov", videoPreset: "highest", icon: "video"),
            Preset(
                id: "extract-audio", name: "Extract audio", nameKey: "preset.extract_audio",
                targetFormat: "m4a", audioCodec: "aac", outputPattern: "{name}_audio",
                icon: "music.note", caption: "M4A"
            ),
            Preset(
                id: "extract-audio-wav", name: "Extract audio (WAV)", nameKey: "preset.extract_audio_wav",
                targetFormat: "wav", outputPattern: "{name}_audio",
                icon: "waveform", caption: "WAV"
            ),
            Preset(
                id: "compress-video", name: "Compress video", nameKey: "preset.compress_video",
                targetFormat: "mp4", onlyIfSmaller: true, videoPreset: "medium",
                outputPattern: "{name}_compressed", icon: "arrow.down.circle", caption: "MP4"
            ),
        ]
    }

    public static func createProfiles() -> [ToolbarProfile] {
        [
            ToolbarProfile(
                id: "images", name: "Images", nameKey: "profile.images", category: .image,
                extensions: ["png", "jpg", "jpeg", "jpe", "webp", "heic", "heif", "avif", "tiff", "tif", "bmp", "gif", "ico"],
                front: ["to-png", "to-jpg", "to-heic", "to-avif", "to-pdf", "half-size"],
                back: ["to-tiff", "to-bmp", "to-gif", "to-ico", "grayscale", "compress-image"],
                icon: "photo.on.rectangle.angled"
            ),
            ToolbarProfile(
                id: "pdf", name: "PDF", nameKey: "profile.pdf", category: .pdf,
                extensions: ["pdf"],
                front: ["to-png", "to-jpg", "to-txt", "merge-pdf"],
                back: ["to-tiff", "to-heic", "to-avif"],
                icon: "doc.richtext"
            ),
            ToolbarProfile(
                id: "audio", name: "Audio", nameKey: "profile.audio", category: .audio,
                extensions: ["m4a", "wav", "wave", "aiff", "aif", "mp3", "aac", "flac"],
                front: ["to-m4a", "to-wav", "to-aiff", "to-alac"],
                back: [],
                icon: "waveform"
            ),
            ToolbarProfile(
                id: "video", name: "Video", nameKey: "profile.video", category: .video,
                extensions: ["mp4", "mov", "m4v"],
                front: ["to-mp4", "mp4-720", "to-mov", "to-gif", "extract-audio"],
                back: ["compress-video", "extract-audio-wav"],
                icon: "film"
            ),
            ToolbarProfile(
                id: "text", name: "Text & Markdown", nameKey: "profile.text", category: .text,
                extensions: ["txt", "md", "markdown", "html", "htm", "rtf"],
                front: ["to-pdf", "to-txt", "to-md", "to-html", "to-rtf"],
                back: [],
                icon: "doc.text"
            ),
            ToolbarProfile(
                id: "mixed", name: "Mixed files", nameKey: "profile.mixed", category: .image,
                extensions: [],
                front: ["to-pdf", "merge-pdf", "to-png", "to-jpg", "to-txt"],
                back: [],
                isFallback: true,
                icon: "square.stack.3d.up"
            ),
        ]
    }
}
