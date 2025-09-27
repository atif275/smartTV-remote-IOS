from flask import Flask, request, jsonify
import yt_dlp
import re
import os

app = Flask(__name__)

@app.route('/extract', methods=['GET'])
def extract_video():
    url = request.args.get('url')
    if not url:
        return jsonify({"error": "No URL provided"}), 400
    
    try:
        # Configure yt-dlp options
        ydl_opts = {
            'quiet': True,
            'no_warnings': True,
            'extract_flat': False,
            'no_check_certificate': True,
            'format': 'best',  # Just to get all format info
        }
        
        # Extract video information
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(url, download=False)
            
            # Store all formats
            all_formats = []
            
            # Process all available formats
            if 'formats' in info:
                for f in info.get('formats', []):
                    # Skip formats without direct URLs
                    if not f.get('url'):
                        continue
                    
                    # Skip HLS manifests which aren't directly playable on Chromecast
                    if 'manifest.googlevideo.com' in f.get('url', '') or '.m3u8' in f.get('url', ''):
                        continue
                    
                    # Create a standardized format object
                    format_info = {
                        'url': f.get('url', ''),
                        'format_id': f.get('format_id', ''),
                        'ext': f.get('ext', '').lower(),
                        'resolution': f.get('resolution', ''),
                        'filesize': f.get('filesize', 0),
                        'format_note': f.get('format_note', ''),
                        'acodec': f.get('acodec', 'none'),
                        'vcodec': f.get('vcodec', 'none'),
                        'fps': f.get('fps', 0),
                        'tbr': f.get('tbr', 0),
                        'height': f.get('height', 0),
                        'width': f.get('width', 0),
                    }
                    
                    # Ensure height is an integer
                    if format_info['height'] is None:
                        format_info['height'] = 0
                    
                    # Add category information for UI grouping
                    
                    # Media type category
                    if format_info['acodec'] != 'none' and format_info['vcodec'] != 'none':
                        format_info['media_type'] = 'Audio+Video'
                    elif format_info['acodec'] != 'none':
                        format_info['media_type'] = 'Audio only'
                    elif format_info['vcodec'] != 'none':
                        format_info['media_type'] = 'Video only'
                    else:
                        format_info['media_type'] = 'Unknown'
                    
                    # Resolution category
                    height = format_info['height']
                    if height >= 1080:
                        format_info['resolution_category'] = '1080p+'
                    elif height >= 720:
                        format_info['resolution_category'] = '720p'
                    elif height >= 480:
                        format_info['resolution_category'] = '480p'
                    elif height >= 360:
                        format_info['resolution_category'] = '360p'
                    elif height > 0:
                        format_info['resolution_category'] = 'Low quality'
                    else:
                        format_info['resolution_category'] = 'Audio only'
                    
                    # Quality label for display
                    if height > 0:
                        format_info['quality'] = f"{height}p"
                        if format_info['fps'] >= 50:
                            format_info['quality'] += f" {format_info['fps']}fps"
                    else:
                        format_info['quality'] = 'Audio'
                        if format_info['tbr'] > 0:
                            format_info['quality'] += f" {int(format_info['tbr'])}kbps"
                    
                    # Add format to our list
                    all_formats.append(format_info)
            
            # Filter out duplicates by grouping by resolution
            filtered_formats = []
            seen_resolutions = set()
            
            # Sort by resolution (highest first)
            all_formats.sort(key=lambda x: x.get('height', 0), reverse=True)
            
            # Filter to common resolutions with preference for formats with audio
            target_resolutions = [1080, 720, 480, 360, 240]
            
            for target in target_resolutions:
                # Find formats at this resolution
                formats_at_res = [f for f in all_formats if abs(f.get('height', 0) - target) < 10]
                
                if formats_at_res:
                    # Prefer formats with audio
                    with_audio = [f for f in formats_at_res if f['acodec'] != 'none']
                    if with_audio:
                        filtered_formats.append(with_audio[0])
                    else:
                        filtered_formats.append(formats_at_res[0])
            
            # Add some audio only formats if there are any
            audio_formats = [f for f in all_formats if f['media_type'] == 'Audio only']
            if audio_formats:
                # Sort by bitrate
                audio_formats.sort(key=lambda x: x.get('tbr', 0), reverse=True)
                # Add the best audio format
                filtered_formats.append(audio_formats[0])
            
            if not filtered_formats:
                filtered_formats = all_formats
            
            # Return formats with video metadata
            return jsonify({
                "formats": filtered_formats,
                "title": info.get('title', 'Unknown Title'),
                "thumbnail": info.get('thumbnail', ''),
                "duration": info.get('duration', 0),
                "description": info.get('description', ''),
                "channel": info.get('channel', ''),
                "uploader": info.get('uploader', '')
            })
            
    except Exception as e:
        # Add error details
        import traceback
        error_details = traceback.format_exc()
        print(f"Error in format extraction: {error_details}")
        return jsonify({"error": str(e), "details": error_details}), 500

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 5001))
    app.run(host='0.0.0.0', port=port, debug=True) 