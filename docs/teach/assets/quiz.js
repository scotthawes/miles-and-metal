document.querySelectorAll('.quiz').forEach(function (quiz) {
  var correct = Number(quiz.dataset.correct);
  var options = quiz.querySelectorAll('button.option');
  var feedback = quiz.querySelector('.feedback');

  options.forEach(function (button, index) {
    button.addEventListener('click', function () {
      options.forEach(function (other) {
        other.classList.remove('right', 'wrong');
      });
      button.classList.add(index === correct ? 'right' : 'wrong');
      if (feedback) {
        feedback.textContent = index === correct ? quiz.dataset.yes : quiz.dataset.no;
        feedback.hidden = false;
      }
    });
  });
});
