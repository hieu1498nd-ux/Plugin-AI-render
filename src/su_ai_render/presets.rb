# frozen_string_literal: true

module SUAiRender
  # Bộ phong cách kiến trúc tích hợp sẵn (tiếng Việt có dấu đầy đủ).
  module Presets
    LIST = [
      {
        'id' => 'photoreal_preserve',
        'name' => 'Giữ nguyên vật liệu & chi tiết gốc (Khuyên dùng)',
        'category' => 'Chuẩn thực tế',
        'prompt' => 'photorealistic architectural photography, exact same materials colors furniture signage and layout, realistic global illumination, warm architectural lighting, crisp natural shadows, rich wood grain, realistic metallic sheen and glass reflections, ultra sharp detail, 8k uhd, shot on 24mm full-frame lens',
        'negative_prompt' => 'cartoon, sketch, black outlines, 3d viewport, wireframe, blurry, distorted text, garbled letters, altered colors, plastic texture, low quality, oversaturated, watermark, deformed geometry',
        'denoise' => 0.44,
        'tile_strength' => 0.85,
        'controlnet_strength' => 0.40
      },
      {
        'id' => 'traditional_wood_hall',
        'name' => 'Nội thất Gỗ truyền thống / Phòng truyền thống / Phòng thờ',
        'category' => 'Nội thất',
        'prompt' => 'photorealistic luxury Vietnamese traditional ceremonial hall interior photography, rich dark polished walnut and mahogany carved wood, gleaming brass and gold bronze ornaments, warm architectural spotlight glow from ceiling track lights, natural herringbone dark timber flooring, realistic soft shadows and ambient occlusion, museum-grade interior lighting, ultra crisp wood carvings, architectural digest, 24mm lens',
        'negative_prompt' => 'white tablecloth, pale wood, scandinavian, minimalist white, cartoon, sketch, black outlines, blurry, melted details, distorted gold lettering, plastic, lowres, watermark',
        'denoise' => 0.42,
        'tile_strength' => 0.86,
        'controlnet_strength' => 0.42
      },
      {
        'id' => 'modern_exterior',
        'name' => 'Ngoại thất Hiện đại (Ban ngày)',
        'category' => 'Ngoại thất',
        'prompt' => 'photorealistic architectural exterior photography, modern contemporary house, crisp natural daylight, realistic concrete glass and warm oak wood facade, clear blue sky with soft clouds, lush green landscaping, true glass reflections, global illumination, architectural digest, sharp 8k detail',
        'negative_prompt' => 'cartoon, sketch, black outlines, 3d render, clay model, blurry, distorted lines, crooked walls, low quality, oversaturated, watermark, text',
        'denoise' => 0.56,
        'tile_strength' => 0.70,
        'controlnet_strength' => 0.52
      },
      {
        'id' => 'golden_hour_villa',
        'name' => 'Biệt thự Giờ vàng (Hoàng hôn)',
        'category' => 'Ngoại thất',
        'prompt' => 'photorealistic luxury villa at golden hour sunset, warm glowing interior lights visible through floor-to-ceiling windows, dramatic warm evening sky, realistic stone and timber facade, lush tropical plants, reflective wet stone driveway, cinematic architectural photography, 8k uhd',
        'negative_prompt' => 'cartoon, flat lighting, black outlines, harsh noon sun, blurry, distorted geometry, lowres, watermark, plastic materials',
        'denoise' => 0.60,
        'tile_strength' => 0.65,
        'controlnet_strength' => 0.55
      },
      {
        'id' => 'night_architecture',
        'name' => 'Ngoại thất Ban đêm (Ánh sáng đèn)',
        'category' => 'Ngoại thất',
        'prompt' => 'photorealistic modern architecture at blue hour night, warm architectural LED strip lighting, glowing interior rooms, deep twilight blue sky, realistic glass reflections, dramatic landscape uplighting, high contrast, professional night architectural photography',
        'negative_prompt' => 'daytime, bright sky, overexposed, noisy, grainy, blurry, distorted geometry, cartoon, sketch, watermark',
        'denoise' => 0.64,
        'tile_strength' => 0.58,
        'controlnet_strength' => 0.62
      },
      {
        'id' => 'minimalist_interior',
        'name' => 'Nội thất Hiện đại / Tối giản',
        'category' => 'Nội thất',
        'prompt' => 'photorealistic contemporary interior photography, soft natural daylight through windows, warm wood textures, matte architectural plaster walls, subtle recessed warm lighting, realistic global illumination and soft contact shadows, high-end interior design magazine, ultra crisp textures',
        'negative_prompt' => 'cluttered, cartoon, black outlines, 3d render, plastic texture, warped furniture, crooked walls, blurry, low quality, watermark',
        'denoise' => 0.50,
        'tile_strength' => 0.78,
        'controlnet_strength' => 0.48
      },
      {
        'id' => 'indochine_interior',
        'name' => 'Nội thất Đông Dương (Indochine)',
        'category' => 'Nội thất',
        'prompt' => 'photorealistic luxury Indochine style interior photography, dark tropical walnut wood paneling, rattan woven accents, patterned cement tiles, warm brass pendant lighting, cream plaster walls, tropical indoor palm plant, soft natural daylight, refined Vietnamese architectural heritage, ultra detailed',
        'negative_prompt' => 'modern sci-fi, neon, cartoon, black outlines, blurry, distorted furniture, plastic look, lowres, watermark',
        'denoise' => 0.52,
        'tile_strength' => 0.76,
        'controlnet_strength' => 0.48
      },
      {
        'id' => 'tropical_resort',
        'name' => 'Biệt thự Nghỉ dưỡng Nhiệt đới',
        'category' => 'Ngoại thất',
        'prompt' => 'photorealistic tropical resort villa architecture, natural stone walls, teak timber louvers, swimming pool with crystal clear water reflections, lush palm trees and monstera foliage, sunny Bali Vietnam resort atmosphere, crisp shadows, architectural photography',
        'negative_prompt' => 'snow, winter, urban skyscrapers, cartoon, sketch, black outlines, blurry, distorted geometry, watermark, low quality',
        'denoise' => 0.58,
        'tile_strength' => 0.68,
        'controlnet_strength' => 0.55
      },
      {
        'id' => 'urban_townhouse',
        'name' => 'Mặt tiền Nhà phố Việt Nam',
        'category' => 'Ngoại thất',
        'prompt' => 'photorealistic contemporary Vietnamese townhouse facade, vertical timber slats, raw concrete, recessed balconies with hanging tropical greenery, glass railings, warm recessed soffit lights, realistic street sidewalk context, natural daylight, architectural photography',
        'negative_prompt' => 'cartoon, sketch, black outlines, distorted perspective, crooked balconies, blurry, low quality, watermark',
        'denoise' => 0.54,
        'tile_strength' => 0.74,
        'controlnet_strength' => 0.55
      },
      {
        'id' => 'white_maquette',
        'name' => 'Mô hình Kiến trúc (Giấy / Gỗ mô hình)',
        'category' => 'Ý tưởng',
        'prompt' => 'architectural physical scale model photography, matte white museum board and basswood maquette, soft studio softbox lighting, subtle depth of field, clean shadows, presentation model on light gray table, ultra crisp detail',
        'negative_prompt' => 'photorealistic people, messy, blurry, noisy, distorted edges, text, watermark',
        'denoise' => 0.58,
        'tile_strength' => 0.40,
        'controlnet_strength' => 0.75
      }
    ].freeze

    module_function

    def all
      LIST
    end

    def find(id)
      LIST.find { |p| p['id'] == id.to_s }
    end
  end
end
