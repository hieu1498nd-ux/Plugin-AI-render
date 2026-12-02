# frozen_string_literal: true

module SUAiRender
  # Built-in architectural render presets tailored for SketchUp models.
  module Presets
    LIST = [
      {
        'id' => 'modern_exterior',
        'name' => 'Ngoai that Hien dai (Ban ngay)',
        'category' => 'Ngoai that',
        'prompt' => 'photorealistic architectural exterior photography, modern contemporary house, crisp daylight, clear blue sky with soft clouds, realistic concrete glass and natural warm oak wood facade, manicured green garden, reflections on glass, architectural digest, sharp focus, ultra detailed',
        'negative_prompt' => 'cartoon, sketch, 3d render, clay model, blurry, distorted lines, crooked walls, low quality, oversaturated, watermark, text',
        'denoise' => 0.62,
        'controlnet_strength' => 0.78
      },
      {
        'id' => 'golden_hour_villa',
        'name' => 'Biet thu Gio vang (Hoang hon)',
        'category' => 'Ngoai that',
        'prompt' => 'photorealistic luxury villa at golden hour sunset, warm glowing interior lights visible through floor-to-ceiling windows, dramatic warm evening sky, realistic stone facade, tropical plants, wet reflective driveway, cinematic architectural photography, 8k uhd',
        'negative_prompt' => 'cartoon, flat lighting, harsh noon sun, blurry, distorted geometry, lowres, watermark, text, plastic materials',
        'denoise' => 0.68,
        'controlnet_strength' => 0.75
      },
      {
        'id' => 'night_architecture',
        'name' => 'Ngoai that Ban dem (Den LED)',
        'category' => 'Ngoai that',
        'prompt' => 'photorealistic modern architecture at blue hour night, warm architectural LED strip lighting, glowing interior rooms, deep twilight blue sky, realistic glass reflections, dramatic landscape uplighting, high contrast, professional night architectural photography',
        'negative_prompt' => 'daytime, bright sky, overexposed, noisy, grainy, blurry, distorted geometry, cartoon, sketch, watermark',
        'denoise' => 0.72,
        'controlnet_strength' => 0.78
      },
      {
        'id' => 'minimalist_interior',
        'name' => 'Noi that Toi gian (Minimalist)',
        'category' => 'Noi that',
        'prompt' => 'photorealistic minimalist modern interior photography, soft natural sunlight streaming through sheer curtains, warm oak wood flooring, matte plaster walls, linen sofa, soft global illumination, subtle shadows, architectural interior magazine, ultra realistic textures',
        'negative_prompt' => 'cluttered, messy, cartoon, 3d render, plastic texture, warped furniture, crooked walls, blurry, low quality, watermark',
        'denoise' => 0.60,
        'controlnet_strength' => 0.80
      },
      {
        'id' => 'indochine_interior',
        'name' => 'Noi that Indochine (Dong Duong)',
        'category' => 'Noi that',
        'prompt' => 'photorealistic luxury Indochine style interior design, dark tropical walnut wood paneling, rattan woven accents, patterned cement tiles, warm brass pendant lighting, cream plaster walls, tropical indoor palm plant, soft natural daylight, refined Vietnamese architectural heritage, ultra detailed',
        'negative_prompt' => 'modern sci-fi, neon, cartoon, blurry, distorted furniture, plastic look, lowres, watermark, text',
        'denoise' => 0.65,
        'controlnet_strength' => 0.75
      },
      {
        'id' => 'scandinavian_interior',
        'name' => 'Noi that Bac Au (Scandinavian)',
        'category' => 'Noi that',
        'prompt' => 'photorealistic Scandinavian interior design, bright airy room, light birch wood, white matte walls, cozy wool textiles, soft diffused daylight from large windows, indoor plants, clean lines, high-end real estate photography, sharp detail',
        'negative_prompt' => 'dark moody, cluttered, cartoon, sketch, blurry, warped lines, low quality, watermark',
        'denoise' => 0.60,
        'controlnet_strength' => 0.80
      },
      {
        'id' => 'tropical_resort',
        'name' => 'Resort Nhiet doi (Tropical)',
        'category' => 'Ngoai that',
        'prompt' => 'photorealistic tropical resort villa architecture, natural stone walls, teak timber louvers, infinity swimming pool with crystal clear water reflections, lush palm trees and monstera foliage, sunny Bali Vietnam resort atmosphere, crisp shadows, architectural photography',
        'negative_prompt' => 'snow, winter, urban skyscrapers, cartoon, sketch, blurry, distorted geometry, watermark, low quality',
        'denoise' => 0.66,
        'controlnet_strength' => 0.74
      },
      {
        'id' => 'urban_townhouse',
        'name' => 'Nha pho Viet Nam (Mat tien)',
        'category' => 'Ngoai that',
        'prompt' => 'photorealistic contemporary Vietnamese townhouse facade, vertical timber slats, raw concrete, recessed balconies with hanging tropical greenery, glass railings, warm recessed soffit lights, realistic street sidewalk context, natural overcast daylight, architectural photography',
        'negative_prompt' => 'cartoon, sketch, distorted perspective, crooked balconies, blurry, low quality, watermark, text',
        'denoise' => 0.62,
        'controlnet_strength' => 0.82
      },
      {
        'id' => 'white_maquette',
        'name' => 'Mo hinh Kien truc (Clay / Maquette)',
        'category' => 'Concept',
        'prompt' => 'architectural physical scale model photography, matte white museum board and basswood maquette, soft studio softbox lighting, subtle depth of field, clean shadows, presentation model on light gray table, ultra crisp detail',
        'negative_prompt' => 'photorealistic people, messy, blurry, noisy, distorted edges, text, watermark',
        'denoise' => 0.55,
        'controlnet_strength' => 0.85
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
