const exerciseCatalog = [
  { id: 'neutral', display_name: 'Neutral', description: 'Resting facial posture.' },
  { id: 'smile', display_name: 'Smile', description: 'Lift mouth corners symmetrically.' },
  { id: 'eye_close', display_name: 'Eye Close', description: 'Close both eyes gently and hold.' },
  { id: 'eyebrow_raise', display_name: 'Eyebrow Raise', description: 'Raise both eyebrows evenly.' },
  { id: 'cheek_puff', display_name: 'Cheek Puff', description: 'Puff both cheeks and maintain pressure.' },
];

function createExerciseCatalog() {
  return {
    list() {
      return exerciseCatalog;
    },
  };
}

module.exports = { createExerciseCatalog };
