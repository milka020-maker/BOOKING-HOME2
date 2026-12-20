package com.bookinghome.ultra
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.key.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.bookinghome.ultra.ui.theme.*

private data class Apartment(val title: String, val price: Int, val rating: String)
private val apartments = listOf(
 Apartment("Резиденция Регистан Пентхаус",150,"4.9"), Apartment("Бухара Бутик Лофт",120,"4.9"),
 Apartment("Ташкент Скай Вилла",210,"4.9"), Apartment("Самарканд Панорама",140,"4.9"),
 Apartment("Хива Дворик",115,"4.8"), Apartment("Шёлковый Путь Резиденция",175,"4.9"),
 Apartment("Старый город Сьют",105,"4.8"), Apartment("Апартаменты Голубой Купол",160,"4.9"),
 Apartment("Ташкент Гарден Резиденция",190,"4.9"), Apartment("Бухарский Дворик Сьют",130,"4.8")
)
class MainActivity : ComponentActivity() {
 override fun onCreate(savedInstanceState: Bundle?) {
  super.onCreate(savedInstanceState)
  window.decorView.systemUiVisibility = 5894 or 1024 or 512
  setContent { UltraHome() }
 }
}
@Composable private fun UltraHome() {
 var selectedTab by remember { mutableIntStateOf(0) }
 var selectedApartment by remember { mutableIntStateOf(-1) }
 MaterialTheme {
  BoxWithConstraints(Modifier.fillMaxSize().background(Navy)) {
   Column(Modifier.fillMaxSize().padding(start=46.dp, top=32.dp)) {
    Row(Modifier.fillMaxWidth().height(58.dp), verticalAlignment=Alignment.CenterVertically) {
     Text("⌂", color=Blue, fontSize=29.sp, fontWeight=FontWeight.Medium)
     Spacer(Modifier.width(10.dp))
     Text("Booking Home", color=White, fontSize=20.sp, fontWeight=FontWeight.SemiBold)
     Spacer(Modifier.width(68.dp))
     listOf("Главная","Доп. услуги","Погода","Кабинет гостя").forEachIndexed { index, label ->
      val active = selectedTab == index
      Box(Modifier.padding(end=8.dp).background(if(active) White.copy(.14f) else Color.Transparent, RoundedCornerShape(16.dp))
       .border(1.dp, White.copy(if(active).18f else 0f), RoundedCornerShape(16.dp)).focusable()
       .onPreviewKeyEvent { e -> if(e.type==KeyEventType.KeyUp && e.key==Key.DirectionCenter){selectedTab=index;true}else false }
       .padding(horizontal=14.dp, vertical=8.dp)) {
       Text(label, color=White.copy(if(active)1f else .75f), fontSize=14.sp, fontWeight=if(active) FontWeight.SemiBold else FontWeight.Medium)
      }
     }
    }
    Spacer(Modifier.height(44.dp))
    Box(Modifier.width(582.dp).height(190.dp).background(Glass, RoundedCornerShape(20.dp))
     .border(1.dp, White.copy(.18f), RoundedCornerShape(20.dp)).padding(28.dp), contentAlignment=Alignment.CenterStart) {
     Column {
      Text("Ваш следующий адрес\nв Узбекистане", color=White, fontSize=48.sp, lineHeight=53.sp, fontWeight=FontWeight.Bold)
      Spacer(Modifier.height(10.dp))
      Text("Почувствуйте атмосферу дома", color=White.copy(.70f), fontSize=18.sp)
     }
    }
    Spacer(Modifier.height(64.dp))
    LazyRow(horizontalArrangement=Arrangement.spacedBy(15.dp), contentPadding=PaddingValues(end=24.dp)) {
     itemsIndexed(apartments) { index, apartment ->
      val active = selectedApartment == index
      val cardScale by animateFloatAsState(if(active)1.05f else 1f, tween(180), label="cardScale")
      Column(Modifier.width(298.dp).height(216.dp).scale(cardScale)
       .background(Glass, RoundedCornerShape(16.dp))
       .border(if(active)2.dp else 1.dp, if(active)Orange else White.copy(.18f), RoundedCornerShape(16.dp))
       .focusable().onPreviewKeyEvent { e ->
        if(e.type==KeyEventType.KeyUp) when(e.key) {
         Key.DirectionDown -> { selectedApartment=0; true }
         Key.DirectionLeft -> { selectedApartment=(selectedApartment-1).coerceAtLeast(0); true }
         Key.DirectionRight -> { selectedApartment=(selectedApartment+1).coerceAtMost(apartments.lastIndex); true }
         Key.DirectionUp -> { selectedApartment=-1; true }
         else -> false
        } else false
       }) {
       Box(Modifier.fillMaxWidth().height(130.dp).background(Brush.verticalGradient(listOf(Color(0xFF34445D),Color(0xFF172338))))) {
        Box(Modifier.padding(8.dp).background(Color.Black.copy(.45f),RoundedCornerShape(10.dp)).padding(horizontal=8.dp, vertical=3.dp)) {
         Text("★ " + apartment.rating, color=White, fontSize=11.sp)
        }
       }
       Column(Modifier.fillMaxSize().padding(horizontal=12.dp, vertical=7.dp), verticalArrangement=Arrangement.SpaceBetween) {
        Text(apartment.title, color=White, fontSize=16.sp, fontWeight=FontWeight.SemiBold, maxLines=1)
        Row(verticalAlignment=Alignment.CenterVertically) {
         Text("$" + apartment.price, color=White, fontSize=15.sp, fontWeight=FontWeight.SemiBold)
         Text(" / ночь", color=White.copy(.65f), fontSize=12.sp)
        }
       }
      }
     }
    }
    if(selectedApartment>=0) {
     Spacer(Modifier.height(8.dp))
     Box(Modifier.background(Glass,RoundedCornerShape(14.dp)).padding(horizontal=14.dp, vertical=4.dp)) {
      Text("Подробнее", color=White, fontSize=12.sp)
     }
    }
   }
  }
 }
}